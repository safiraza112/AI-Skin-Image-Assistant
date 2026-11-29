import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../data/conditions_data.dart';
import '../models/prediction_result.dart';

/// Thrown when the bundled .tflite model is missing or cannot be loaded.
class ModelUnavailableException implements Exception {
  final String message;
  const ModelUnavailableException(this.message);
  @override
  String toString() => message;
}

/// Thrown when the picked file is not a decodable image.
class InvalidImageException implements Exception {
  final String message;
  const InvalidImageException(this.message);
  @override
  String toString() => message;
}

const int _inputSize = 224;

/// Runs in a background isolate: decode -> fix orientation -> resize 224x224
/// -> raw RGB floats in 0..255 (the model contains its own MobileNetV2 scaling).
Float32List _preprocess(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported or corrupted image');
  }
  if (decoded.width < 32 || decoded.height < 32) {
    throw const FormatException('Image is too small');
  }
  final oriented = img.bakeOrientation(decoded);
  final resized = img.copyResize(
    oriented,
    width: _inputSize,
    height: _inputSize,
    interpolation: img.Interpolation.linear,
  );
  final double scale = 255.0 / resized.maxChannelValue.toDouble();
  final out = Float32List(_inputSize * _inputSize * 3);
  var i = 0;
  for (var y = 0; y < _inputSize; y++) {
    for (var x = 0; x < _inputSize; x++) {
      final p = resized.getPixel(x, y);
      out[i++] = p.r.toDouble() * scale;
      out[i++] = p.g.toDouble() * scale;
      out[i++] = p.b.toDouble() * scale;
    }
  }
  return out;
}

/// On-device MobileNetV2 classifier (TensorFlow Lite). No internet needed.
class OnDeviceClassifier {
  OnDeviceClassifier._();
  static final OnDeviceClassifier instance = OnDeviceClassifier._();

  static const String modelAsset = 'assets/models/skin_model.tflite';
  static const String labelsAsset = 'assets/models/labels.json';
  static const List<String> _defaultLabels = ['acne', 'eczema', 'fungal', 'healthy', 'lesion', 'psoriasis'];

  // Training folder name -> app condition id (same aliases as the backend).
  static const Map<String, String> _folderToId = {
    'acne': 'acne',
    'acne_vulgaris': 'acne',
    'eczema': 'eczema',
    'atopic_eczema': 'eczema',
    'atopic_dermatitis': 'eczema',
    'dermatitis': 'eczema',
    'fungal': 'fungal',
    'fungal_infection': 'fungal',
    'tinea': 'fungal',
    'ringworm': 'fungal',
    'psoriasis': 'psoriasis',
    'plaque_psoriasis': 'psoriasis',
    'lesion': 'lesion',
    'suspicious_lesion': 'lesion',
    'pigmented_lesion': 'lesion',
    'melanoma': 'lesion',
    'healthy': 'healthy',
    'healthy_skin': 'healthy',
    'normal': 'healthy',
    'normal_skin': 'healthy',
  };

  Interpreter? _interpreter;
  List<String>? _labelIds;
  String? _loadError;
  bool _loadAttempted = false;

  bool get isLoaded => _interpreter != null;
  String? get loadError => _loadError;

  /// Loads the model once. Returns true if it is ready.
  Future<bool> ensureLoaded() async {
    if (_interpreter != null) return true;
    if (_loadAttempted && _loadError != null) return false;
    _loadAttempted = true;
    try {
      ByteData data;
      try {
        data = await rootBundle.load(modelAsset);
      } catch (_) {
        _loadError = 'skin_model.tflite is not bundled in the app yet (frontend/assets/models/).';
        return false;
      }
      final modelBytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (modelBytes.length < 1024) {
        _loadError = 'skin_model.tflite looks empty or invalid.';
        return false;
      }

      final options = InterpreterOptions()..threads = math.max(1, math.min(4, Platform.numberOfProcessors));
      final interpreter = Interpreter.fromBuffer(modelBytes, options: options);

      final outputCount = interpreter.getOutputTensor(0).shape.last;
      final labels = await _loadLabelIds();
      if (labels.length != outputCount) {
        interpreter.close();
        _loadError = 'Model has $outputCount outputs but labels.json lists ${labels.length} classes.';
        return false;
      }
      _interpreter = interpreter;
      _labelIds = labels;
      _loadError = null;
      return true;
    } catch (e) {
      debugPrint('TFLite load failed: $e');
      _loadError = 'The on-device AI model could not be loaded on this phone.';
      return false;
    }
  }

  Future<List<String>> _loadLabelIds() async {
    List<String> folders = _defaultLabels;
    try {
      final raw = await rootBundle.loadString(labelsAsset);
      final decoded = jsonDecode(raw);
      if (decoded is List && decoded.isNotEmpty) {
        folders = decoded.map((e) => e.toString()).toList();
      } else if (decoded is Map && decoded.isNotEmpty) {
        // Also accept class_indices.json format {"acne": 0, ...}
        final entries = decoded.entries.toList()
          ..sort((a, b) => (int.tryParse('${a.value}') ?? 0).compareTo(int.tryParse('${b.value}') ?? 0));
        folders = entries.map((e) => e.key.toString()).toList();
      }
    } catch (_) {
      debugPrint('labels.json missing - using default alphabetical labels');
    }
    return folders.map((f) {
      final key = f.trim().toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
      return _folderToId[key] ?? key;
    }).toList();
  }

  /// Classifies the image file and builds a full report from local clinical data.
  Future<PredictionResult> predict({
    required String imagePath,
    required String bodyArea,
    required String duration,
    required List<String> symptoms,
  }) async {
    final ready = await ensureLoaded();
    final interpreter = _interpreter;
    final labelIds = _labelIds;
    if (!ready || interpreter == null || labelIds == null) {
      throw ModelUnavailableException(_loadError ?? 'On-device model is not available.');
    }

    Uint8List bytes;
    try {
      bytes = await File(imagePath).readAsBytes();
    } catch (_) {
      throw const InvalidImageException('Could not read the selected image. Please choose another photo.');
    }
    if (bytes.isEmpty) {
      throw const InvalidImageException('The selected image is empty. Please choose another photo.');
    }

    Float32List pixels;
    try {
      pixels = await compute(_preprocess, bytes);
    } catch (e) {
      debugPrint('Preprocess failed: $e');
      throw const InvalidImageException(
        'This file is not a supported image (or it is corrupted). Please use a clear JPG or PNG photo.',
      );
    }

    // Shape [1, 224, 224, 3]
    var k = 0;
    final input = [
      List.generate(
        _inputSize,
        (_) => List.generate(_inputSize, (_) {
          final px = <double>[pixels[k], pixels[k + 1], pixels[k + 2]];
          k += 3;
          return px;
        }),
      ),
    ];
    final output = [List<double>.filled(labelIds.length, 0.0)];

    try {
      interpreter.run(input, output);
    } catch (e) {
      debugPrint('TFLite run failed: $e');
      throw const ModelUnavailableException('The on-device AI model failed while analyzing. Please try again.');
    }

    var probs = output.first.map((v) => v.isFinite ? v : 0.0).toList();
    final sum = probs.fold<double>(0, (a, b) => a + b);
    if (sum <= 0 || (sum - 1).abs() > 0.05) {
      final maxV = probs.reduce(math.max);
      final exps = probs.map((v) => math.exp(v - maxV)).toList();
      final total = exps.fold<double>(0, (a, b) => a + b);
      probs = exps.map((v) => v / total).toList();
    }

    // Merge by condition id (in case two folders map to the same id).
    final byId = <String, double>{};
    for (var i = 0; i < labelIds.length; i++) {
      byId[labelIds[i]] = (byId[labelIds[i]] ?? 0) + probs[i] * 100.0;
    }
    final ranked = byId.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = SkinConditions.byId(ranked.first.key) ?? SkinConditions.all.first;

    double round1(double v) => (v * 10).roundToDouble() / 10;

    return PredictionResult(
      conditionId: top.id,
      conditionName: top.backendName,
      category: top.category,
      confidence: round1(ranked.first.value),
      topPredictions: ranked.take(3).map((e) {
        final c = SkinConditions.byId(e.key);
        return TopPrediction(label: c?.backendName ?? e.key, conditionId: e.key, probability: round1(e.value));
      }).toList(),
      urgencyLevel: top.urgencyLevel,
      urgencyTitle: top.urgencyTitle,
      overview: top.description,
      careTips: top.careTips,
      redFlags: top.redFlags,
      doctorAdvice: top.urgencyText,
      bodyArea: bodyArea,
      duration: duration,
      symptoms: symptoms,
      inferenceMode: 'on_device_tflite',
      disclaimer: 'Preliminary AI awareness only. Not a substitute for professional medical diagnosis.',
    );
  }
}
