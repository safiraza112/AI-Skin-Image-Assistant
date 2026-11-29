import 'package:flutter/material.dart';

import '../data/conditions_data.dart';
import '../models/prediction_result.dart';
import '../models/scan_record.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/settings_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/export_summary_dialog.dart';

/// Screen 4: Clinical screening report.
class ResultsScreen extends StatefulWidget {
  final PredictionResult result;
  final String? imagePath;
  final ScanRecord? savedRecord;

  const ResultsScreen({super.key, required this.result, this.imagePath, this.savedRecord});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  int _tab = 0; // 0 overview, 1 care, 2 red flags
  late bool _saved = widget.savedRecord != null;
  bool _saving = false;

  PredictionResult get r => widget.result;

  Future<void> _save() async {
    if (_saved || _saving) return;
    setState(() => _saving = true);
    try {
      var storedPath = '';
      final source = widget.imagePath;
      if (SettingsService.keepImages && source != null && source.isNotEmpty) {
        try {
          storedPath = await ImageService.persistScanImage(source);
        } catch (e) {
          debugPrint('Could not keep image copy: $e');
          storedPath = '';
        }
      }
      await DatabaseService.instance.insertScan(ScanRecord.fromResult(r, imagePath: storedPath));
      AppState.instance.historyChanged();
      if (!mounted) return;
      setState(() => _saved = true);
      showAppSnack(context, 'Screening report saved to history!');
      AppState.instance.goTab(AppState.tabHistory);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      debugPrint('Save failed: $e');
      if (mounted) showAppSnack(context, 'Could not save to local history. Please try again.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            _topBar(),
            const SizedBox(height: 12),
            _predictionCard(),
            if (r.isHeuristic || r.confidence < 50) ...[
              const SizedBox(height: 10),
              _qualityNote(),
            ],
            const SizedBox(height: 12),
            _urgencyBanner(),
            const SizedBox(height: 12),
            _differential(),
            const SizedBox(height: 12),
            _guidanceTabs(),
            const SizedBox(height: 12),
            DisclaimerBox(
              text:
                  'Generated for preliminary educational awareness only. Does not replace a certified dermatologist’s clinical examination or biopsy.',
            ),
            const SizedBox(height: 12),
            _bottomActions(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () => Navigator.of(context).maybePop(),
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
          child: Text('AI Screening Report', textAlign: TextAlign.center, style: AppText.display(size: 14)),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            minimumSize: const Size(0, 34),
            side: const BorderSide(color: AppColors.slate200),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () => showExportSummaryDialog(context, r),
          icon: const Icon(Icons.share_rounded, size: 14, color: AppColors.teal600),
          label: Text('Share', style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.slate700)),
        ),
      ],
    );
  }

  Widget _predictionCard() {
    final c = r.condition;
    final conf = r.confidence.clamp(0, 100).toDouble();
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              ScanThumbnail(imagePath: widget.imagePath, patternType: c.patternType, size: 64, radius: 16),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.teal50, borderRadius: BorderRadius.circular(6)),
                          child: Text('AI TOP MATCH', style: AppText.caps(size: 9, color: AppColors.teal700)),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '• ${r.bodyArea} (${r.duration})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: 10, weight: FontWeight.w500, color: AppColors.slate400),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(SkinConditions.byId(r.conditionId)?.name ?? r.conditionName,
                        style: AppText.display(size: 16, height: 1.2)),
                    const SizedBox(height: 2),
                    Text(
                      r.category.isNotEmpty ? r.category : c.category,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: 11, color: AppColors.slate500),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _gauge(conf),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.slate200),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('CNN Confidence Score',
                          style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.slate600)),
                    ),
                    Text('${conf.toStringAsFixed(1)}%', style: AppText.display(size: 14, color: AppColors.teal700)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: conf / 100),
                    duration: const Duration(milliseconds: 700),
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: AppColors.slate200,
                      valueColor: const AlwaysStoppedAnimation<Color>(AppColors.teal500),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Divider(height: 1, color: AppColors.slate200),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.memory_rounded, size: 12, color: AppColors.teal600),
                    const SizedBox(width: 4),
                    Text(
                        r.isOnDevice
                            ? 'MobileNetV2 \u2022 On-device'
                            : (r.isHeuristic ? 'Heuristic demo' : 'MobileNetV2 \u2022 Server'),
                        style: AppText.body(size: 10, color: AppColors.slate400)),
                    const Spacer(),
                    Flexible(
                      child: Text(
                        r.symptoms.isEmpty ? 'No extra symptoms logged' : 'Logged: ${r.symptoms.join(', ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppText.body(size: 10, color: AppColors.slate400),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _gauge(double conf) {
    return SizedBox(
      width: 58,
      height: 58,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: conf / 100),
        duration: const Duration(milliseconds: 800),
        builder: (context, value, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: value,
              strokeWidth: 6,
              backgroundColor: AppColors.slate100,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.teal600),
            ),
            Center(
              child: Text('${(value * 100).round()}%', style: AppText.display(size: 12, color: AppColors.teal700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _qualityNote() {
    final text = r.isHeuristic
        ? 'Demo mode: the server has no trained model loaded yet, so this result uses a colour heuristic. Train the model and copy it into backend/models/.'
        : 'Low confidence result. Retake the photo in bright light, 10–15 cm away, with the spot centred.';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.amber50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.amber200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.amber600),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppText.body(size: 11, color: AppColors.amber900, height: 1.45))),
        ],
      ),
    );
  }

  Widget _urgencyBanner() {
    final s = UrgencyStyle.of(r.urgencyLevel);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: s.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: s.iconBackground, borderRadius: BorderRadius.circular(10)),
            child: Icon(s.icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.urgencyTitle, style: AppText.body(size: 12, weight: FontWeight.w700, color: s.title)),
                const SizedBox(height: 3),
                Text(r.doctorAdvice, style: AppText.body(size: 11, color: s.text, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _differential() {
    final items = r.topPredictions.isNotEmpty
        ? r.topPredictions
        : [TopPrediction(label: r.conditionName, conditionId: r.conditionId, probability: r.confidence)];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('DIFFERENTIAL CLASS PROBABILITIES',
                    style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate800, letterSpacing: 0.6)),
              ),
              Text('Softmax Top-3', style: AppText.body(size: 10, color: AppColors.slate400)),
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(items.length, (i) {
            final t = items[i];
            final first = i == 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.label,
                          style: AppText.body(
                            size: 12,
                            weight: first ? FontWeight.w700 : FontWeight.w500,
                            color: first ? AppColors.slate900 : AppColors.slate600,
                          ),
                        ),
                      ),
                      Text(
                        '${t.probability.toStringAsFixed(1)}%',
                        style: AppText.body(
                          size: 12,
                          weight: FontWeight.w700,
                          color: first ? AppColors.teal700 : AppColors.slate500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (t.probability / 100).clamp(0.0, 1.0).toDouble(),
                      minHeight: 8,
                      backgroundColor: AppColors.slate100,
                      valueColor: AlwaysStoppedAnimation<Color>(first ? AppColors.teal600 : AppColors.slate400),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final active = _tab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: active
                ? [BoxShadow(color: AppColors.slate900.op(0.06), blurRadius: 4, offset: const Offset(0, 1))]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: AppText.body(
                size: 11,
                weight: active ? FontWeight.w700 : FontWeight.w600,
                color: active ? AppColors.teal700 : AppColors.slate500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bulletList(List<String> items, {required bool danger}) {
    if (items.isEmpty) {
      return Text('No guidance available.', style: AppText.body(size: 12, color: AppColors.slate400));
    }
    return Column(
      children: items
          .map(
            (t) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: danger ? AppColors.rose50.op(0.7) : AppColors.slate50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: danger ? AppColors.rose100 : AppColors.slate100),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    danger ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                    size: 15,
                    color: danger ? AppColors.rose600 : AppColors.teal600,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t,
                      style: AppText.body(
                        size: 12,
                        height: 1.5,
                        color: danger ? AppColors.rose950 : AppColors.slate600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _guidanceTabs() {
    final c = r.condition;
    Widget panel;
    switch (_tab) {
      case 1:
        panel = _bulletList(r.careTips, danger: false);
        break;
      case 2:
        panel = _bulletList(r.redFlags, danger: true);
        break;
      default:
        panel = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.overview.isNotEmpty ? r.overview : c.description, style: AppText.body(size: 12, height: 1.55)),
            const SizedBox(height: 10),
            Text('AI VISUAL FEATURE MARKERS:', style: AppText.caps(size: 10)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: c.visualMarkers
                  .map(
                    (m) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.slate100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Text(m, style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.slate700)),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            color: AppColors.slate50,
            child: Row(
              children: [
                _tabButton('Overview', 0),
                _tabButton('Basic Care', 1),
                _tabButton('Red Flags', 2),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.slate100),
          Padding(padding: const EdgeInsets.all(16), child: panel),
        ],
      ),
    );
  }

  Widget _bottomActions() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.slate200),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () => showExportSummaryDialog(context, r),
              icon: const Icon(Icons.ios_share_rounded, size: 16, color: AppColors.teal600),
              label: Text('Export Summary',
                  style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate700)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal600,
                disabledBackgroundColor: AppColors.teal600.op(0.55),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: _saved || _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(_saved ? Icons.check_rounded : Icons.bookmark_rounded, size: 16, color: Colors.white),
              label: Text(_saved ? 'Saved' : 'Save to History',
                  style: AppText.body(size: 12, weight: FontWeight.w700, color: Colors.white)),
            ),
          ),
        ),
      ],
    );
  }
}
