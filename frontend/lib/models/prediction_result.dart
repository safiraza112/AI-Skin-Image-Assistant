import '../data/conditions_data.dart';

String _str(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  final s = v.toString().trim();
  return s.isEmpty ? fallback : s;
}

double _num(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

List<String> _strList(dynamic v) {
  if (v is List) {
    return v.map((e) => e?.toString().trim() ?? '').where((e) => e.isNotEmpty).toList();
  }
  if (v is String && v.trim().isNotEmpty) {
    return v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  return <String>[];
}

class TopPrediction {
  final String label;
  final String conditionId;
  final double probability;

  const TopPrediction({required this.label, required this.conditionId, required this.probability});

  factory TopPrediction.fromJson(Map<String, dynamic> json) {
    final label = _str(json['condition'], 'Unknown');
    final id = _str(json['condition_id'], SkinConditions.byBackendName(label)?.id ?? '');
    return TopPrediction(
      label: label,
      conditionId: id,
      probability: _num(json['probability']).clamp(0, 100).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'condition': label,
        'condition_id': conditionId,
        'probability': probability,
      };
}

/// Parsed response of POST /predict (also stored as JSON in SQLite history).
class PredictionResult {
  final String conditionId;
  final String conditionName;
  final String category;
  final double confidence;
  final List<TopPrediction> topPredictions;
  final String urgencyLevel;
  final String urgencyTitle;
  final String overview;
  final List<String> careTips;
  final List<String> redFlags;
  final String doctorAdvice;
  final String bodyArea;
  final String duration;
  final List<String> symptoms;
  final String inferenceMode;
  final String disclaimer;

  const PredictionResult({
    required this.conditionId,
    required this.conditionName,
    required this.category,
    required this.confidence,
    required this.topPredictions,
    required this.urgencyLevel,
    required this.urgencyTitle,
    required this.overview,
    required this.careTips,
    required this.redFlags,
    required this.doctorAdvice,
    required this.bodyArea,
    required this.duration,
    required this.symptoms,
    required this.inferenceMode,
    required this.disclaimer,
  });

  /// Local encyclopedia entry for this result (always non-null).
  SkinCondition get condition => SkinConditions.resolve(id: conditionId, name: conditionName);

  bool get isHeuristic => inferenceMode == 'heuristic_fallback';

  bool get isOnDevice => inferenceMode == 'on_device_tflite';

  bool get needsDoctor => urgencyLevel == 'prompt' || urgencyLevel == 'urgent';

  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    final name = _str(json['predicted_condition'], 'Unknown');
    final local = SkinConditions.byId(_str(json['condition_id'])) ?? SkinConditions.byBackendName(name);
    final metaRaw = json['metadata'];
    final meta = metaRaw is Map ? Map<String, dynamic>.from(metaRaw) : <String, dynamic>{};

    final topRaw = json['top_predictions'];
    final tops = <TopPrediction>[];
    if (topRaw is List) {
      for (final item in topRaw) {
        if (item is Map) tops.add(TopPrediction.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    final symptomList = _strList(meta['symptom_list']);
    final level = _str(json['urgency_level'], local?.urgencyLevel ?? 'routine');

    return PredictionResult(
      conditionId: local?.id ?? _str(json['condition_id']),
      conditionName: name,
      category: _str(json['category'], local?.category ?? ''),
      confidence: _num(json['confidence_score']).clamp(0, 100).toDouble(),
      topPredictions: tops,
      urgencyLevel: const {'routine', 'prompt', 'urgent'}.contains(level) ? level : 'routine',
      urgencyTitle: _str(json['urgency_title'], local?.urgencyTitle ?? 'Consult a dermatologist'),
      overview: _str(json['overview'], local?.description ?? ''),
      careTips: _strList(json['care_tips']).isNotEmpty ? _strList(json['care_tips']) : (local?.careTips ?? const <String>[]),
      redFlags: _strList(json['red_flags']).isNotEmpty ? _strList(json['red_flags']) : (local?.redFlags ?? const <String>[]),
      doctorAdvice: _str(json['doctor_advice'], local?.urgencyText ?? ''),
      bodyArea: _str(meta['body_area'], 'Unspecified'),
      duration: _str(meta['duration'], 'Unspecified'),
      symptoms: symptomList.isNotEmpty ? symptomList : _strList(meta['symptoms']),
      inferenceMode: _str(meta['inference_mode'], 'unknown'),
      disclaimer: _str(
        json['disclaimer'],
        'Preliminary AI awareness only. Not a substitute for professional medical diagnosis.',
      ),
    );
  }

  /// Same shape as the backend response, so fromJson(toJson()) round-trips.
  Map<String, dynamic> toJson() => {
        'predicted_condition': conditionName,
        'condition_id': conditionId,
        'category': category,
        'confidence_score': confidence,
        'top_predictions': topPredictions.map((e) => e.toJson()).toList(),
        'urgency_level': urgencyLevel,
        'urgency_title': urgencyTitle,
        'overview': overview,
        'care_tips': careTips,
        'red_flags': redFlags,
        'doctor_advice': doctorAdvice,
        'metadata': {
          'body_area': bodyArea,
          'duration': duration,
          'symptoms': symptoms.join(', '),
          'symptom_list': symptoms,
          'inference_mode': inferenceMode,
        },
        'disclaimer': disclaimer,
      };
}
