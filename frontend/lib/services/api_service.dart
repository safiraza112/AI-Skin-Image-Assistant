import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/prediction_result.dart';
import 'image_service.dart';
import 'settings_service.dart';

/// User-friendly error raised by [ApiService]. `message` is safe to show in UI.
class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class HealthStatus {
  final bool online;
  final String inferenceMode;
  final String? fallbackReason;
  final String message;

  const HealthStatus({
    required this.online,
    required this.inferenceMode,
    required this.message,
    this.fallbackReason,
  });
}

class ApiService {
  ApiService._();

  static const Duration predictTimeout = Duration(seconds: 60);
  static const Duration healthTimeout = Duration(seconds: 8);

  static Uri _uri(String path, {String? baseOverride}) {
    final base = SettingsService.normalizeBaseUrl(baseOverride ?? SettingsService.baseUrl);
    if (base == null) {
      throw const ApiException('Backend URL is invalid. Fix it in Profile → Backend API URL.');
    }
    return Uri.parse('$base$path');
  }

  static String _networkHint() =>
      'Cannot reach the AI server at ${SettingsService.baseUrl}. Make sure FastAPI is running '
      '(uvicorn ... --host 0.0.0.0) and the URL in Profile is correct.';

  static String _detailFrom(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map && decoded['detail'] != null) {
        final detail = decoded['detail'];
        if (detail is String) return detail;
        return detail.toString();
      }
    } catch (_) {
      // not JSON
    }
    return '';
  }

  /// Sends the image + clinical context to POST /predict.
  static Future<PredictionResult> predict({
    required String imagePath,
    required String bodyArea,
    required String duration,
    required List<String> symptoms,
  }) async {
    final Uri uri = _uri('/predict');

    Uint8List bytes;
    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        throw const ApiException('The selected image could not be found. Please capture or upload it again.');
      }
      bytes = await file.readAsBytes();
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('readAsBytes failed: $e');
      throw const ApiException('Could not read the selected image. Please choose another photo.');
    }

    if (bytes.isEmpty) {
      throw const ApiException('The selected image is empty. Please choose another photo.');
    }
    if (bytes.length > ImageService.maxUploadBytes) {
      throw const ApiException('Image is larger than 10 MB. Please choose a smaller photo.');
    }

    final subtype = ImageService.detectSubtype(bytes);
    if (SettingsService.stripMetadata && subtype == 'jpeg') {
      bytes = ImageService.stripJpegMetadata(bytes);
    }

    final request = http.MultipartRequest('POST', uri)
      ..fields['body_area'] = bodyArea
      ..fields['duration'] = duration
      ..fields['symptoms'] = symptoms.join(', ')
      ..files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'skin_scan.${ImageService.extensionFor(subtype)}',
        contentType: MediaType('image', subtype),
      ));

    final client = http.Client();
    http.Response response;
    try {
      final streamed = await client.send(request).timeout(predictTimeout);
      response = await http.Response.fromStream(streamed).timeout(predictTimeout);
    } on TimeoutException {
      throw const ApiException('The AI server took too long to respond. Check your connection and try again.');
    } on SocketException {
      throw ApiException(_networkHint());
    } on http.ClientException catch (e) {
      debugPrint('ClientException: $e');
      throw ApiException(_networkHint());
    } on HandshakeException {
      throw const ApiException('Secure connection failed. If your server uses http://, do not use https:// in the URL.');
    } catch (e) {
      debugPrint('Unexpected network error: $e');
      throw ApiException(_networkHint());
    } finally {
      client.close();
    }

    if (response.statusCode == 200) {
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map) throw const FormatException('Response is not a JSON object');
        final map = Map<String, dynamic>.from(decoded);
        if (map['predicted_condition'] == null) {
          throw const FormatException('Missing predicted_condition');
        }
        return PredictionResult.fromJson(map);
      } catch (e) {
        debugPrint('Bad /predict response: $e');
        throw const ApiException('The server returned an unexpected response. Is the URL pointing to the Skin Assistant API?');
      }
    }

    final detail = _detailFrom(response);
    switch (response.statusCode) {
      case 400:
      case 422:
        throw ApiException(
          detail.isNotEmpty ? detail : 'The image could not be processed. Please use a clear JPG or PNG photo.',
          statusCode: response.statusCode,
        );
      case 404:
        throw ApiException('Endpoint /predict not found. Check the Backend API URL in Profile.',
            statusCode: response.statusCode);
      case 413:
        throw ApiException(detail.isNotEmpty ? detail : 'Image is too large for the server.',
            statusCode: response.statusCode);
      default:
        throw ApiException(
          'AI server error (${response.statusCode}). ${detail.isNotEmpty ? detail : 'Please try again shortly.'}',
          statusCode: response.statusCode,
        );
    }
  }

  /// GET /health - used by Profile "Test Connection".
  static Future<HealthStatus> checkHealth({String? baseOverride}) async {
    try {
      final uri = _uri('/health', baseOverride: baseOverride);
      final response = await http.get(uri).timeout(healthTimeout);
      if (response.statusCode != 200) {
        return HealthStatus(
          online: false,
          inferenceMode: 'unknown',
          message: 'Server replied with status ${response.statusCode}.',
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        return const HealthStatus(online: false, inferenceMode: 'unknown', message: 'Unexpected response.');
      }
      final mode = '${decoded['inference_mode'] ?? 'unknown'}';
      final reason = decoded['fallback_reason']?.toString();
      return HealthStatus(
        online: true,
        inferenceMode: mode,
        fallbackReason: reason,
        message: mode == 'cnn_model'
            ? 'Connected • Trained CNN model loaded'
            : 'Connected • Demo heuristic mode (no trained model yet)',
      );
    } on ApiException catch (e) {
      return HealthStatus(online: false, inferenceMode: 'unknown', message: e.message);
    } on TimeoutException {
      return const HealthStatus(online: false, inferenceMode: 'unknown', message: 'Connection timed out.');
    } catch (e) {
      debugPrint('Health check failed: $e');
      return const HealthStatus(
        online: false,
        inferenceMode: 'unknown',
        message: 'Server is offline or unreachable from this device.',
      );
    }
  }
}
