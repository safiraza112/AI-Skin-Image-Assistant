// Pure-Dart unit tests (no network / plugins needed).
// Run with:  flutter test
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:skin_assistant/data/conditions_data.dart';
import 'package:skin_assistant/models/prediction_result.dart';
import 'package:skin_assistant/services/image_service.dart';
import 'package:skin_assistant/services/settings_service.dart';

void main() {
  test('six supported conditions with unique ids', () {
    expect(SkinConditions.all.length, 6);
    expect(SkinConditions.all.map((c) => c.id).toSet().length, 6);
    expect(SkinConditions.byBackendName('Healthy Skin')?.id, 'healthy');
  });

  test('PredictionResult parses backend JSON and round-trips', () {
    final json = {
      'predicted_condition': 'Healthy Skin',
      'condition_id': 'healthy',
      'category': 'No Acute Dermatological Anomaly',
      'confidence_score': 97.0,
      'top_predictions': [
        {'condition': 'Healthy Skin', 'condition_id': 'healthy', 'probability': 97.0},
        {'condition': 'Suspicious Lesion', 'condition_id': 'lesion', 'probability': 2.0},
      ],
      'urgency_level': 'routine',
      'urgency_title': 'No Immediate Dermatological Concern',
      'overview': 'ok',
      'care_tips': ['a', 'b'],
      'red_flags': ['c'],
      'doctor_advice': 'd',
      'metadata': {
        'body_area': 'Face / Neck',
        'duration': 'Few Days',
        'symptoms': 'Itching, Redness',
        'symptom_list': ['Itching', 'Redness'],
        'inference_mode': 'cnn_model',
      },
      'disclaimer': 'x',
    };
    final r = PredictionResult.fromJson(json);
    expect(r.conditionId, 'healthy');
    expect(r.isHeuristic, false);
    expect(r.symptoms, ['Itching', 'Redness']);
    final again = PredictionResult.fromJson(r.toJson());
    expect(again.confidence, 97.0);
    expect(again.topPredictions.length, 2);
  });

  test('PredictionResult survives missing fields', () {
    final r = PredictionResult.fromJson({'predicted_condition': 'Acne Vulgaris'});
    expect(r.conditionId, 'acne');
    expect(r.careTips, isNotEmpty);
  });

  test('base URL normalisation', () {
    expect(SettingsService.normalizeBaseUrl(' 192.168.1.5:8000/ '), 'http://192.168.1.5:8000');
    expect(SettingsService.normalizeBaseUrl('http://10.0.2.2:8000/predict'), 'http://10.0.2.2:8000');
    expect(SettingsService.normalizeBaseUrl(''), isNull);
    expect(SettingsService.normalizeBaseUrl('ftp://x'), isNull);
  });

  test('EXIF APP1 segment is removed from JPEG bytes', () {
    final jpeg = Uint8List.fromList([
      0xFF, 0xD8, // SOI
      0xFF, 0xE1, 0x00, 0x06, 0x45, 0x78, 0x69, 0x66, // APP1 (Exif) len 6
      0xFF, 0xDB, 0x00, 0x04, 0x01, 0x02, // DQT len 4
      0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, // SOS + data
      0xFF, 0xD9, // EOI
    ]);
    final out = ImageService.stripJpegMetadata(jpeg);
    expect(out.length, jpeg.length - 8);
    expect(out.sublist(0, 4), [0xFF, 0xD8, 0xFF, 0xDB]);
    expect(ImageService.detectSubtype(out), 'jpeg');
  });
}
