import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/conditions_data.dart';
import '../models/prediction_result.dart';
import '../services/image_service.dart';
import '../theme/app_theme.dart';
import 'common.dart';

String buildSummaryText(PredictionResult r) {
  final symptoms = r.symptoms.isEmpty ? 'None' : r.symptoms.join(', ');
  final top = r.topPredictions
      .map((t) => '  - ${t.label}: ${t.probability.toStringAsFixed(1)}%')
      .join('\n');
  return 'AI Skin Screening Summary\n'
      'Patient: ${AppInfo.developer} (${AppInfo.seatNo})\n'
      'Condition: ${r.conditionName} (${r.confidence.toStringAsFixed(1)}% confidence)\n'
      'Category: ${r.category}\n'
      'Body Area: ${r.bodyArea} (${r.duration})\n'
      'Symptoms: $symptoms\n'
      'Guidance: ${r.urgencyTitle}\n'
      'Doctor Advice: ${r.doctorAdvice}\n'
      '${top.isNotEmpty ? 'Top Predictions:\n$top\n' : ''}'
      'Disclaimer: ${r.disclaimer}';
}

/// "Dermatologist Handoff Card" modal with Copy Text + Save Card.
Future<void> showExportSummaryDialog(BuildContext context, PredictionResult result) {
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.slate950.op(0.65),
    builder: (dialogContext) => _ExportDialog(result: result),
  );
}

class _ExportDialog extends StatefulWidget {
  final PredictionResult result;
  const _ExportDialog({required this.result});

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  bool _saving = false;

  Widget _row(String label, String value, {Color valueColor = AppColors.slate800, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text(label, style: AppText.body(size: 12, color: AppColors.slate400))),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppText.body(size: 12, weight: bold ? FontWeight.w700 : FontWeight.w600, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final navigator = Navigator.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: buildSummaryText(widget.result)));
      navigator.pop();
      messenger?.hideCurrentSnackBar();
      if (mounted) showAppSnack(context, 'Clinical summary copied to clipboard!');
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not copy to clipboard.', error: true);
    }
  }

  Future<void> _saveCard() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final path = await ImageService.saveReportText(buildSummaryText(widget.result));
      if (!mounted) return;
      final fileName = path.split(RegExp(r'[\\/]')).last;
      Navigator.of(context).pop();
      showAppSnack(context, 'Report card saved in app documents: $fileName');
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not save the report card on this device.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.assignment_outlined, color: AppColors.teal600, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('Dermatologist Handoff Card', style: AppText.display(size: 14))),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(color: AppColors.slate100, shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, size: 16, color: AppColors.slate600),
                  ),
                ),
              ],
            ),
            const Divider(height: 24, color: AppColors.slate100),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.slate50,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.slate200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('Patient ID:', '${AppInfo.developer} (${AppInfo.seatNo})', bold: true),
                  _row('AI Prediction:', '${r.conditionName} (${r.confidence.toStringAsFixed(1)}%)',
                      valueColor: AppColors.teal700, bold: true),
                  _row('Affected Site:', '${r.bodyArea} • ${r.duration}'),
                  _row('Reported Symptoms:', r.symptoms.isEmpty ? 'None' : r.symptoms.join(', ')),
                  const Divider(height: 14, color: AppColors.slate200),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Triage Note: ',
                          style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate700),
                        ),
                        TextSpan(text: r.urgencyTitle, style: AppText.body(size: 11, color: AppColors.slate600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.slate900,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _copy,
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: Text('Copy Text',
                          style: AppText.body(size: 12, weight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.teal600,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _saving ? null : _saveCard,
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.download_rounded, size: 16),
                      label: Text('Save Card',
                          style: AppText.body(size: 12, weight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
