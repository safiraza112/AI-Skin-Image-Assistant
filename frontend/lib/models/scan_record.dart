import 'dart:convert';

import '../data/conditions_data.dart';
import 'prediction_result.dart';

/// One saved screening in the local SQLite history table.
class ScanRecord {
  final int? id;
  final DateTime createdAt;
  final String conditionId;
  final String conditionName;
  final double confidence;
  final String urgencyLevel;
  final String bodyArea;
  final String duration;
  final String symptoms;
  final String imagePath;
  final String resultJson;

  const ScanRecord({
    this.id,
    required this.createdAt,
    required this.conditionId,
    required this.conditionName,
    required this.confidence,
    required this.urgencyLevel,
    required this.bodyArea,
    required this.duration,
    required this.symptoms,
    required this.imagePath,
    required this.resultJson,
  });

  factory ScanRecord.fromResult(PredictionResult result, {required String imagePath}) => ScanRecord(
        createdAt: DateTime.now(),
        conditionId: result.conditionId,
        conditionName: result.conditionName,
        confidence: result.confidence,
        urgencyLevel: result.urgencyLevel,
        bodyArea: result.bodyArea,
        duration: result.duration,
        symptoms: result.symptoms.join(', '),
        imagePath: imagePath,
        resultJson: jsonEncode(result.toJson()),
      );

  bool get needsDoctor => urgencyLevel == 'prompt' || urgencyLevel == 'urgent';

  SkinCondition get condition => SkinConditions.resolve(id: conditionId, name: conditionName);

  /// Full report. Falls back to local data if the stored JSON is damaged.
  PredictionResult get result {
    try {
      final decoded = jsonDecode(resultJson);
      if (decoded is Map) return PredictionResult.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      // fall through to rebuild from columns
    }
    final c = condition;
    return PredictionResult.fromJson({
      'predicted_condition': conditionName,
      'condition_id': c.id,
      'category': c.category,
      'confidence_score': confidence,
      'top_predictions': [
        {'condition': conditionName, 'condition_id': c.id, 'probability': confidence},
      ],
      'urgency_level': urgencyLevel,
      'urgency_title': c.urgencyTitle,
      'overview': c.description,
      'care_tips': c.careTips,
      'red_flags': c.redFlags,
      'doctor_advice': c.urgencyText,
      'metadata': {
        'body_area': bodyArea,
        'duration': duration,
        'symptoms': symptoms,
        'inference_mode': 'unknown',
      },
    });
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'created_at': createdAt.toIso8601String(),
        'condition_id': conditionId,
        'condition_name': conditionName,
        'confidence': confidence,
        'urgency_level': urgencyLevel,
        'body_area': bodyArea,
        'duration': duration,
        'symptoms': symptoms,
        'image_path': imagePath,
        'result_json': resultJson,
      };

  factory ScanRecord.fromMap(Map<String, Object?> map) {
    double conf = 0;
    final rawConf = map['confidence'];
    if (rawConf is num) conf = rawConf.toDouble();
    return ScanRecord(
      id: map['id'] is int ? map['id'] as int : int.tryParse('${map['id']}'),
      createdAt: DateTime.tryParse('${map['created_at'] ?? ''}') ?? DateTime.now(),
      conditionId: '${map['condition_id'] ?? ''}',
      conditionName: '${map['condition_name'] ?? 'Unknown'}',
      confidence: conf,
      urgencyLevel: '${map['urgency_level'] ?? 'routine'}',
      bodyArea: '${map['body_area'] ?? 'Unspecified'}',
      duration: '${map['duration'] ?? 'Unspecified'}',
      symptoms: '${map['symptoms'] ?? ''}',
      imagePath: '${map['image_path'] ?? ''}',
      resultJson: '${map['result_json'] ?? '{}'}',
    );
  }
}
