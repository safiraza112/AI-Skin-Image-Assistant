import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/conditions_data.dart';
import '../models/prediction_result.dart';
import '../services/api_service.dart';
import '../services/prediction_service.dart';
import '../services/settings_service.dart';
import '../services/image_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/skin_pattern.dart';
import 'results_screen.dart';

/// Screen 3: AI Skin Scanner (camera / gallery / demo samples + clinical context).
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  final AppState _app = AppState.instance;

  late final AnimationController _laser;

  String? _imagePath; // real photo (camera / gallery)
  String _sampleId = 'acne'; // demo sample when no photo is selected
  String _duration = 'Few Days';
  final Set<String> _symptoms = <String>{};
  bool _flash = false;
  bool _grid = false;
  bool _picking = false;
  bool _analyzing = false;
  int _stage = 0;
  Timer? _stageTimer;

  static const List<(String, String)> _durations = [
    ('Days', 'Few Days'),
    ('Weeks', '2–4 Weeks'),
    ('Months', '1+ Months'),
  ];

  static const List<(String, String)> _stages = [
    ('Stage 1/3: Preprocessing Image...', 'Resizing 224×224 & removing metadata'),
    ('Stage 2/3: CNN Feature Extraction...', 'MobileNetV2 analyzing texture, border & erythema'),
    ('Stage 3/3: Clinical Triage Synthesis...', 'Computing softmax probabilities & care guidelines'),
  ];

  @override
  void initState() {
    super.initState();
    _laser = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
    _app.addListener(_onAppChanged);
    _consumePendingSample();
    _recoverLostImage();
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChanged);
    _stageTimer?.cancel();
    _laser.dispose();
    super.dispose();
  }

  void _onAppChanged() {
    if (!mounted) return;
    _consumePendingSample();
    setState(() {}); // body area badge may have changed
  }

  void _consumePendingSample() {
    final id = _app.takePendingSample();
    if (id != null && SkinConditions.byId(id) != null) {
      _imagePath = null;
      _sampleId = id;
    }
  }

  /// Android can kill the app while the camera is open; recover that photo.
  Future<void> _recoverLostImage() async {
    if (!Platform.isAndroid) return;
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return;
      final file = response.file;
      if (file != null && mounted) {
        setState(() => _imagePath = file.path);
      }
    } catch (e) {
      debugPrint('retrieveLostData failed: $e');
    }
  }

  Future<void> _pick(ImageSource source) async {
    if (_picking || _analyzing) return;
    setState(() => _picking = true);
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (file == null) return; // user cancelled
      final f = File(file.path);
      if (!await f.exists() || await f.length() == 0) {
        if (mounted) showAppSnack(context, 'The selected image is empty. Please try again.', warning: true);
        return;
      }
      if (!mounted) return;
      setState(() => _imagePath = file.path);
      showAppSnack(
        context,
        source == ImageSource.camera ? 'Macro frame captured! Ready for AI.' : 'Gallery image uploaded & ready',
      );
    } on PlatformException catch (e) {
      debugPrint('Image picker error: ${e.code} ${e.message}');
      if (!mounted) return;
      final denied = e.code.contains('denied') || e.code.contains('access');
      showAppSnack(
        context,
        denied
            ? 'Permission denied. Allow camera / photos access in your phone Settings.'
            : (source == ImageSource.camera
                ? 'Camera is not available on this device.'
                : 'Could not open the gallery.'),
        error: true,
      );
    } catch (e) {
      debugPrint('Image picker failed: $e');
      if (mounted) showAppSnack(context, 'Could not load the image. Please try another one.', error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _chooseSample(String id) {
    if (_analyzing) return;
    setState(() {
      _imagePath = null;
      _sampleId = id;
    });
  }

  Future<String> _resolveImagePath() async {
    final path = _imagePath;
    if (path != null && path.isNotEmpty) return path;
    final bytes = await SkinPatternPainter.renderPng(_sampleId);
    return ImageService.writeTempBytes(bytes, 'demo_sample_$_sampleId.png');
  }

  Future<void> _runAnalysis() async {
    if (_analyzing || _picking) return;
    setState(() {
      _analyzing = true;
      _stage = 0;
    });
    _laser.repeat(reverse: true);
    _stageTimer?.cancel();
    _stageTimer = Timer.periodic(const Duration(milliseconds: 850), (_) {
      if (!mounted) return;
      if (_stage < _stages.length - 1) setState(() => _stage++);
    });

    String? usedPath;
    PredictionResult? result;
    try {
      usedPath = await _resolveImagePath();
      final outputs = await Future.wait<Object?>([
        PredictionService.predict(
          imagePath: usedPath,
          bodyArea: _app.bodyArea,
          duration: _duration,
          symptoms: _symptoms.toList(),
        ),
        Future<void>.delayed(const Duration(milliseconds: 1800)),
      ]);
      result = outputs.first as PredictionResult;
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, error: true);
    } catch (e) {
      debugPrint('Analysis failed: $e');
      if (mounted) showAppSnack(context, 'Analysis failed. Please try again.', error: true);
    } finally {
      _stageTimer?.cancel();
      _laser.stop();
      if (mounted) setState(() => _analyzing = false);
    }

    final finalResult = result;
    if (finalResult == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ResultsScreen(result: finalResult, imagePath: usedPath)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        _topBar(),
        const SizedBox(height: 12),
        _viewfinder(),
        const SizedBox(height: 12),
        _captureRow(),
        const SizedBox(height: 14),
        _contextCard(),
        const SizedBox(height: 14),
        _samples(),
        const SizedBox(height: 16),
        GradientButton(
          label: _analyzing ? 'Analyzing...' : 'Run AI Skin Analysis',
          icon: Icons.auto_fix_high_rounded,
          loading: _analyzing,
          onPressed: _runAnalysis,
        ),
      ],
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => _app.goTab(AppState.tabHome),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.slate200),
            ),
            child: const Icon(Icons.chevron_left_rounded, size: 20, color: AppColors.slate600),
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Text('AI Skin Scanner', style: AppText.display(size: 14)),
              Text('Macro Vision + Symptom Context', style: AppText.body(size: 10, color: AppColors.slate400)),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFA7F3D0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.circle, size: 7, color: AppColors.emerald600),
              const SizedBox(width: 4),
              Text(SettingsService.useOnDevice ? 'On-Device' : 'FastAPI',
                  style: AppText.body(size: 10, weight: FontWeight.w700, color: AppColors.emerald700)),
            ],
          ),
        ),
      ],
    );
  }

  /// L-shaped teal focus corner. quarterTurns: 0=top-left, 1=top-right, 2=bottom-right, 3=bottom-left.
  Widget _corner(int quarterTurns) {
    return RotatedBox(
      quarterTurns: quarterTurns,
      child: const CustomPaint(size: Size(24, 24), painter: _CornerPainter()),
    );
  }

  Widget _roundIconButton(IconData icon, bool active, Color activeColor, VoidCallback onTap) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: active ? activeColor.op(0.25) : AppColors.slate950.op(0.75),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.op(0.1)),
        ),
        child: Icon(icon, size: 15, color: active ? activeColor : Colors.white.op(0.8)),
      ),
    );
  }

  Widget _viewfinder() {
    final sample = SkinConditions.byId(_sampleId) ?? SkinConditions.all.first;
    final path = _imagePath;
    return Container(
      height: 240,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.slate950,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.slate800, width: 2),
        boxShadow: [BoxShadow(color: AppColors.slate900.op(0.2), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Preview
          if (path != null)
            Image.file(
              File(path),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Text('Preview unavailable', style: AppText.body(size: 12, color: AppColors.slate400)),
              ),
            )
          else
            SkinPatternView(patternType: sample.patternType),

          // Rule-of-thirds grid
          if (_grid)
            IgnorePointer(
              child: Column(
                children: List.generate(
                  3,
                  (r) => Expanded(
                    child: Row(
                      children: List.generate(
                        3,
                        (c) => Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              border: Border(
                                right: c < 2 ? BorderSide(color: Colors.white.op(0.25)) : BorderSide.none,
                                bottom: r < 2 ? BorderSide(color: Colors.white.op(0.25)) : BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Macro focus reticle
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Stack(
                children: [
                  Positioned(top: 0, left: 0, child: _corner(0)),
                  Positioned(top: 0, right: 0, child: _corner(1)),
                  Positioned(bottom: 0, left: 0, child: _corner(3)),
                  Positioned(bottom: 0, right: 0, child: _corner(2)),
                  Center(
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.teal300.op(0.5)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Top controls
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.slate950.op(0.75),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.op(0.1)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wb_sunny_rounded, size: 12, color: AppColors.amber400),
                      const SizedBox(width: 5),
                      Text('Use Bright Natural Light',
                          style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.emerald300)),
                    ],
                  ),
                ),
                const Spacer(),
                _roundIconButton(Icons.bolt_rounded, _flash, AppColors.amber400, () {
                  setState(() => _flash = !_flash);
                  showAppSnack(
                    context,
                    _flash
                        ? 'Flash preferred: turn on the flash in the camera screen'
                        : 'Flash preference off',
                    warning: _flash,
                  );
                }),
                const SizedBox(width: 6),
                _roundIconButton(Icons.grid_on_rounded, _grid, AppColors.teal300, () {
                  setState(() => _grid = !_grid);
                  showAppSnack(context, _grid ? 'Alignment Grid On' : 'Alignment Grid Off');
                }),
              ],
            ),
          ),

          // Bottom label
          Positioned(
            left: 12,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.slate950.op(0.75),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.op(0.1)),
              ),
              child: Text(
                path != null ? 'Your Photo Ready' : 'Demo Sample: ${sample.shortName}',
                style: AppText.body(
                  size: 10,
                  weight: FontWeight.w600,
                  color: path != null ? AppColors.teal300 : Colors.white,
                ),
              ),
            ),
          ),
          if (path != null)
            Positioned(
              right: 12,
              bottom: 10,
              child: InkWell(
                onTap: _analyzing ? null : () => setState(() => _imagePath = null),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.slate950.op(0.75),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.close_rounded, size: 12, color: Colors.white),
                      const SizedBox(width: 3),
                      Text('Remove', style: AppText.body(size: 10, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),

          // CNN inference overlay
          if (_analyzing) _scanningOverlay(),
        ],
      ),
    );
  }

  Widget _scanningOverlay() {
    final stage = _stages[_stage < _stages.length ? _stage : _stages.length - 1];
    final progress = (_stage + 1) / _stages.length;
    return Container(
      color: AppColors.slate950.op(0.85),
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _laser,
            builder: (context, _) => Align(
              alignment: Alignment(0, -0.88 + 1.76 * _laser.value),
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: AppColors.teal400,
                  boxShadow: [BoxShadow(color: AppColors.teal400.op(0.9), blurRadius: 16)],
                ),
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.teal500.op(0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.teal400.op(0.4)),
                    ),
                    child: const Icon(Icons.memory_rounded, color: AppColors.teal300, size: 24),
                  ),
                  const SizedBox(height: 10),
                  Text(stage.$1,
                      textAlign: TextAlign.center, style: AppText.display(size: 14, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text(stage.$2,
                      textAlign: TextAlign.center,
                      style: AppText.body(size: 11, color: AppColors.teal200.op(0.8))),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 208,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: progress),
                        duration: const Duration(milliseconds: 300),
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 6,
                          backgroundColor: AppColors.slate800,
                          valueColor: const AlwaysStoppedAnimation<Color>(AppColors.teal400),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _captureRow() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.slate900,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _picking || _analyzing ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_rounded, size: 16, color: AppColors.teal400),
              label: Text('Capture Frame', style: AppText.body(size: 12, weight: FontWeight.w600, color: Colors.white)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.slate200),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _picking || _analyzing ? null : () => _pick(ImageSource.gallery),
              icon: const Icon(Icons.image_rounded, size: 16, color: AppColors.teal600),
              label: Text('Gallery Upload',
                  style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.slate700)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _contextCard() {
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 15, color: AppColors.teal600),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Clinical Context (Optional)',
                    style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate800)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: AppColors.teal50, borderRadius: BorderRadius.circular(6)),
                child: Text(_app.bodyArea,
                    style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.teal700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Body Area:', style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.slate400)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: SkinConditions.bodyAreas
                .map((a) => _miniChip(a, _app.bodyArea == a, () => _app.setBodyArea(a)))
                .toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SizedBox(
                width: 60,
                child: Text('Duration:',
                    style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.slate400)),
              ),
              ..._durations.map(
                (d) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Material(
                      color: _duration == d.$2 ? AppColors.teal600 : AppColors.slate100,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() => _duration = d.$2),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Center(
                            child: Text(
                              d.$1,
                              style: AppText.body(
                                size: 10,
                                weight: FontWeight.w600,
                                color: _duration == d.$2 ? Colors.white : AppColors.slate600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text('Associated Symptoms:',
              style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.slate400)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: SkinConditions.symptomOptions
                .map((s) => _miniChip(s, _symptoms.contains(s), () {
                      setState(() {
                        if (!_symptoms.remove(s)) _symptoms.add(s);
                      });
                    }))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _miniChip(String label, bool selected, VoidCallback onTap) {
    return Material(
      color: selected ? AppColors.teal50 : AppColors.slate100,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: selected ? AppColors.teal400 : AppColors.slate200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: AppText.body(
              size: 10,
              weight: FontWeight.w600,
              color: selected ? AppColors.teal800 : AppColors.slate600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _samples() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Demo Samples (for testing without a camera):',
                  style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate700)),
            ),
            Text('6 Cases', style: AppText.body(size: 10, color: AppColors.slate400)),
          ],
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.25,
          children: SkinConditions.all.map((c) {
            final active = _imagePath == null && _sampleId == c.id;
            return Material(
              color: active ? AppColors.teal50 : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: active ? AppColors.teal500 : AppColors.slate200, width: active ? 1.6 : 1),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _chooseSample(c.id),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Container(
                          width: double.infinity,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                          child: SkinPatternView(patternType: c.patternType),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 10, weight: FontWeight.w700, color: AppColors.slate800),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const r = 8.0;
    final paint = Paint()
      ..color = AppColors.teal400
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(1, size.height)
      ..lineTo(1, r + 1)
      ..arcToPoint(const Offset(r + 1, 1), radius: const Radius.circular(r))
      ..lineTo(size.width, 1);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
