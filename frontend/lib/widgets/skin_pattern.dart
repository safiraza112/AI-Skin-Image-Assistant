import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Dermatological illustration (port of the prototype's SVG generator).
/// Drawn in a 250x230 "viewBox" and scaled with BoxFit.cover behaviour.
class SkinPatternPainter extends CustomPainter {
  final String patternType;
  const SkinPatternPainter(this.patternType);

  static const double _vw = 250;
  static const double _vh = 230;

  Paint _fill(int hex, double opacity) => Paint()
    ..color = Color(hex).op(opacity)
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;

  Paint _stroke(int hex, double opacity, double width) => Paint()
    ..color = Color(hex).op(opacity)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  void _dashed(Canvas canvas, Path path, Paint paint, double dash, double gap) {
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        final end = math.min(d + dash, metric.length);
        canvas.drawPath(metric.extractPath(d, end), paint);
        d += dash + gap;
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final scale = math.max(size.width / _vw, size.height / _vh);
    canvas.translate((size.width - _vw * scale) / 2, (size.height - _vh * scale) / 2);
    canvas.scale(scale);

    // Skin base
    canvas.drawRect(const Rect.fromLTWH(0, 0, _vw, _vh), _fill(0xFFF1C5A8, 1));
    canvas.drawCircle(const Offset(125, 110), 115, _fill(0xFFF9DCC8, 0.55));

    switch (patternType) {
      case 'acne':
        canvas.drawCircle(const Offset(88, 82), 12, _fill(0xFFF43F5E, 0.32));
        canvas.drawCircle(const Offset(88, 82), 4.5, _fill(0xFFBE123C, 0.8));
        canvas.drawCircle(const Offset(152, 112), 15, _fill(0xFFF43F5E, 0.28));
        canvas.drawCircle(const Offset(152, 112), 5.5, _fill(0xFFBE123C, 0.85));
        canvas.drawCircle(const Offset(152, 112), 2, _fill(0xFFFFF1F2, 0.9));
        canvas.drawCircle(const Offset(112, 150), 10, _fill(0xFFFB7185, 0.38));
        canvas.drawCircle(const Offset(112, 150), 4, _fill(0xFF9F1239, 0.75));
        canvas.drawCircle(const Offset(170, 75), 8, _fill(0xFFF43F5E, 0.35));
        break;
      case 'eczema':
        canvas.drawOval(Rect.fromCenter(center: const Offset(125, 115), width: 108, height: 76), _fill(0xFFEA580C, 0.24));
        canvas.drawOval(Rect.fromCenter(center: const Offset(122, 114), width: 76, height: 50), _fill(0xFFDC2626, 0.22));
        final p1 = Path()
          ..moveTo(90, 105)
          ..quadraticBezierTo(115, 92, 138, 108)
          ..quadraticBezierTo(161, 124, 162, 115);
        _dashed(canvas, p1, _stroke(0xFFFFF7ED, 0.75, 2.2), 4, 3);
        final p2 = Path()
          ..moveTo(96, 124)
          ..quadraticBezierTo(125, 134, 152, 118);
        _dashed(canvas, p2, _stroke(0xFFFFF7ED, 0.7, 2), 3, 3);
        break;
      case 'fungal':
        canvas.drawCircle(const Offset(125, 115), 35, _fill(0xFFFCA5A5, 0.14));
        canvas.drawCircle(const Offset(125, 115), 46, _stroke(0xFFDC2626, 0.48, 7.5));
        final ring = Path()..addOval(Rect.fromCircle(center: const Offset(125, 115), radius: 46));
        _dashed(canvas, ring, _stroke(0xFFFFF1F2, 0.85, 2), 5, 4);
        break;
      case 'psoriasis':
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(78, 80, 94, 68), const Radius.circular(28)),
          _fill(0xFFDC2626, 0.38),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(88, 90, 74, 48), const Radius.circular(20)),
          _fill(0xFFF8FAFC, 0.72),
        );
        final scales = _stroke(0xFF94A3B8, 1, 2.5);
        canvas.drawLine(const Offset(96, 105), const Offset(152, 101), scales);
        canvas.drawLine(const Offset(94, 118), const Offset(156, 122), scales);
        canvas.drawLine(const Offset(102, 129), const Offset(146, 127), scales);
        break;
      case 'lesion':
        final outer = Path()
          ..moveTo(102, 88)
          ..cubicTo(130, 74, 162, 94, 155, 124)
          ..cubicTo(148, 152, 110, 156, 94, 134)
          ..cubicTo(80, 116, 85, 96, 102, 88)
          ..close();
        canvas.drawPath(outer, _fill(0xFF451A03, 0.75));
        final inner = Path()
          ..moveTo(112, 98)
          ..cubicTo(128, 92, 144, 104, 140, 121)
          ..cubicTo(135, 136, 114, 138, 105, 123)
          ..close();
        canvas.drawPath(inner, _fill(0xFF1C0A00, 0.7));
        canvas.drawCircle(const Offset(132, 108), 6, _fill(0xFF78350F, 0.6));
        break;
      default: // healthy
        for (final o in const [Offset(95, 95), Offset(145, 85), Offset(125, 135), Offset(160, 145)]) {
          canvas.drawCircle(o, 1.5, _fill(0xFFC89678, 0.45));
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SkinPatternPainter oldDelegate) => oldDelegate.patternType != patternType;

  /// Renders the illustration to PNG bytes (used to send demo samples to /predict).
  static Future<Uint8List> renderPng(String patternType, {int width = 500, int height = 460}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
    SkinPatternPainter(patternType).paint(canvas, Size(width.toDouble(), height.toDouble()));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode sample image');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
      picture.dispose();
    }
  }
}

/// Fills its parent with the condition illustration.
class SkinPatternView extends StatelessWidget {
  final String patternType;
  const SkinPatternView({super.key, required this.patternType});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: SkinPatternPainter(patternType),
        child: const SizedBox.expand(),
      ),
    );
  }
}


/// Real photo from assets/conditions/<id>.jpg; falls back to the drawn
/// illustration if the photo file is missing.
class ConditionImage extends StatelessWidget {
  final String conditionId;
  final String patternType;
  const ConditionImage({super.key, required this.conditionId, required this.patternType});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/conditions/$conditionId.jpg',
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => SkinPatternView(patternType: patternType),
    );
  }
}
