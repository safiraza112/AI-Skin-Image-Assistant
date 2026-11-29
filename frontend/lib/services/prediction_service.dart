import '../models/prediction_result.dart';
import 'api_service.dart';
import 'on_device_classifier.dart';
import 'settings_service.dart';

/// Chooses where the AI runs:
///  1. On-device TFLite model (default, free, offline, works on any Android phone)
///  2. FastAPI server (optional, or automatic fallback if the phone model is missing)
class PredictionService {
  PredictionService._();

  static Future<PredictionResult> predict({
    required String imagePath,
    required String bodyArea,
    required String duration,
    required List<String> symptoms,
  }) async {
    if (!SettingsService.useOnDevice) {
      return ApiService.predict(imagePath: imagePath, bodyArea: bodyArea, duration: duration, symptoms: symptoms);
    }

    try {
      return await OnDeviceClassifier.instance.predict(
        imagePath: imagePath,
        bodyArea: bodyArea,
        duration: duration,
        symptoms: symptoms,
      );
    } on InvalidImageException catch (e) {
      throw ApiException(e.message, statusCode: 400);
    } on ModelUnavailableException catch (deviceError) {
      // Phone model not available -> try the server as a fallback.
      try {
        return await ApiService.predict(
          imagePath: imagePath,
          bodyArea: bodyArea,
          duration: duration,
          symptoms: symptoms,
        );
      } on ApiException catch (serverError) {
        if (serverError.statusCode == 400 || serverError.statusCode == 413) rethrow;
        throw ApiException(
          'On-device AI model not available (${deviceError.message}) and the server is not reachable. '
          'Add skin_model.tflite to frontend/assets/models/ and rebuild the APK.',
        );
      }
    }
  }
}
