import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/scan_record.dart';
import '../services/database_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'results_screen.dart';

/// Confirms and wipes all local history. Shared by History + Profile.
Future<void> confirmAndClearHistory(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text('Clear all scan history?', style: AppText.display(size: 16)),
      content: Text(
        'This permanently deletes every saved screening and its photo from this device.',
        style: AppText.body(size: 12, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text('Cancel', style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.slate600)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.rose600),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text('Clear All', style: AppText.body(size: 12, weight: FontWeight.w700, color: Colors.white)),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await DatabaseService.instance.clearAll();
    AppState.instance.historyChanged();
    if (context.mounted) showAppSnack(context, 'All local scan history cleared');
  } catch (e) {
    debugPrint('clearAll failed: $e');
    if (context.mounted) showAppSnack(context, 'Could not clear history. Please try again.', error: true);
  }
}

/// Screen 6: Scan history + analytics (SQLite).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final AppState _app = AppState.instance;
  int _seenRevision = -1;
  List<ScanRecord> _records = const [];
  bool _loading = true;
  String? _error;
  bool _priorityOnly = false;

  @override
  void initState() {
    super.initState();
    _app.addListener(_onAppChanged);
    _load();
  }

  @override
  void dispose() {
    _app.removeListener(_onAppChanged);
    super.dispose();
  }

  void _onAppChanged() {
    if (_app.historyRevision != _seenRevision) _load();
  }

  Future<void> _load() async {
    _seenRevision = _app.historyRevision;
    try {
      final rows = await DatabaseService.instance.getAllScans();
      if (!mounted) return;
      setState(() {
        _records = rows;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      debugPrint('History load failed: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not open the local history database.';
      });
    }
  }

  Future<void> _delete(ScanRecord record) async {
    try {
      await DatabaseService.instance.deleteScan(record);
      _app.historyChanged();
      if (mounted) showAppSnack(context, 'Scan record deleted');
    } catch (e) {
      debugPrint('Delete failed: $e');
      if (mounted) showAppSnack(context, 'Could not delete this record.', error: true);
    }
  }

  void _open(ScanRecord record) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(result: record.result, imagePath: record.imagePath, savedRecord: record),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _records.length;
    final avg = total == 0 ? 0.0 : _records.map((e) => e.confidence).reduce((a, b) => a + b) / total;
    final followUps = _records.where((e) => e.needsDoctor).length;
    final visible = _priorityOnly ? _records.where((e) => e.needsDoctor).toList() : _records;

    return RefreshIndicator(
      color: AppColors.teal600,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Scan History', style: AppText.display(size: 18)),
                    Text('Local SQLite Log (on this device)', style: AppText.body(size: 11, color: AppColors.slate500)),
                  ],
                ),
              ),
              Material(
                color: AppColors.rose50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.rose200),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: total == 0 ? null : () => confirmAndClearHistory(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Text('Clear All',
                        style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.rose600)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text('SCREENING OVERVIEW', style: AppText.caps(size: 11))),
                    Text('$total Record${total == 1 ? '' : 's'}',
                        style: AppText.body(size: 12, weight: FontWeight.w800, color: AppColors.teal700)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _stat('$total', 'Total Scans', AppColors.slate50, AppColors.slate100, AppColors.slate900,
                        AppColors.slate500),
                    const SizedBox(width: 8),
                    _stat(total == 0 ? '—' : '${avg.toStringAsFixed(1)}%', 'Avg Confidence', AppColors.teal50,
                        AppColors.teal100, AppColors.teal700, AppColors.teal800),
                    const SizedBox(width: 8),
                    _stat('$followUps', 'Doctor Visits', AppColors.amber50, AppColors.amber100, AppColors.amber700,
                        AppColors.amber800),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              PillButton(
                label: 'All Scans',
                selected: !_priorityOnly,
                selectedColor: AppColors.slate900,
                onTap: () => setState(() => _priorityOnly = false),
              ),
              const SizedBox(width: 6),
              PillButton(
                label: 'Needs Doctor',
                selected: _priorityOnly,
                selectedColor: AppColors.slate900,
                onTap: () => setState(() => _priorityOnly = true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator(color: AppColors.teal600)),
            )
          else if (_error != null)
            _emptyState(Icons.error_outline_rounded, 'History Unavailable', _error!, showRetry: true)
          else if (visible.isEmpty)
            _emptyState(Icons.folder_open_rounded, 'No Matching Scans',
                'Run a skin image analysis to log your results here.')
          else
            ...visible.map(_tile),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, Color bg, Color border, Color valueColor, Color labelColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: Column(
          children: [
            Text(value, style: AppText.display(size: 16, color: valueColor)),
            const SizedBox(height: 2),
            Text(label, style: AppText.body(size: 10, color: labelColor)),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String text, {bool showRetry = false}) {
    return AppCard(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(color: AppColors.slate100, shape: BoxShape.circle),
            child: Icon(icon, color: AppColors.slate400),
          ),
          const SizedBox(height: 12),
          Text(title, style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.slate700)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: AppText.body(size: 12, color: AppColors.slate400)),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.teal600,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: showRetry ? _load : () => _app.goTab(AppState.tabScan),
            child: Text(showRetry ? 'Retry' : 'Start New Scan',
                style: AppText.body(size: 12, weight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _tile(ScanRecord rec) {
    final c = rec.condition;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        radius: 18,
        padding: const EdgeInsets.all(14),
        onTap: () => _open(rec),
        child: Row(
          children: [
            ScanThumbnail(imagePath: rec.imagePath, patternType: c.patternType, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate900)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.teal50, borderRadius: BorderRadius.circular(20)),
                        child: Text('${rec.confidence.toStringAsFixed(1)}%',
                            style: AppText.body(size: 10, weight: FontWeight.w700, color: AppColors.teal700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('${rec.bodyArea} • ${rec.duration}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: 10, color: AppColors.slate500)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.schedule_rounded, size: 11, color: AppColors.slate400),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(DateFormat('MMM dd, yyyy • hh:mm a').format(rec.createdAt),
                            style: AppText.body(size: 10, color: AppColors.slate400)),
                      ),
                      if (rec.needsDoctor) UrgencyBadge(level: rec.urgencyLevel, label: 'Needs Doctor'),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete record',
              onPressed: () => _delete(rec),
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.slate400),
            ),
          ],
        ),
      ),
    );
  }
}
