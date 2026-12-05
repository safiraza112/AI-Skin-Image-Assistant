import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/conditions_data.dart';
import '../models/scan_record.dart';
import '../services/database_service.dart';
import '../services/settings_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/condition_detail_sheet.dart';
import '../widgets/skin_pattern.dart';
import 'results_screen.dart';

String _firstName() {
  final parts = SettingsService.userName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  return parts.isEmpty ? 'there' : parts.first;
}

String _initials() {
  final parts = SettingsService.userName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final b = parts.length > 1 ? parts.last[0] : '';
  return (parts.first[0] + b).toUpperCase();
}


/// Screen 2: Home dashboard.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AppState _app = AppState.instance;
  int _seenRevision = -1;
  ScanRecord? _latest;
  int _count = 0;
  bool _loading = true;

  static const List<(String, String, IconData)> _quickAreas = [
    ('Face', 'Face / Neck', Icons.face_rounded),
    ('Arms & Hands', 'Arms / Hands', Icons.back_hand_rounded),
    ('Torso / Back', 'Torso / Back', Icons.checkroom_rounded),
    ('Scalp', 'Scalp / Hairline', Icons.face_retouching_natural_rounded),
    ('Legs / Feet', 'Legs / Feet', Icons.directions_walk_rounded),
  ];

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
      final latest = await DatabaseService.instance.getLatestScan();
      final count = await DatabaseService.instance.countScans();
      if (!mounted) return;
      setState(() {
        _latest = latest;
        _count = count;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Home load failed: $e');
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _quickScan(String area) {
    _app.setBodyArea(area);
    _app.goTab(AppState.tabScan);
    showAppSnack(context, 'Body area set to $area');
  }

  void _openLatest() {
    final rec = _latest;
    if (rec == null) {
      _app.goTab(AppState.tabScan);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ResultsScreen(result: rec.result, imagePath: rec.imagePath, savedRecord: rec),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.teal600,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          _header(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(
                  title: 'Quick Scan by Body Area',
                  caps: true,
                  actionLabel: 'Pre-fills Context',
                  onAction: () => _app.goTab(AppState.tabScan),
                ),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _quickAreas.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final a = _quickAreas[i];
                      return PillButton(label: a.$1, icon: a.$3, selected: false, onTap: () => _quickScan(a.$2));
                    },
                  ),
                ),
                const SizedBox(height: 18),
                _uvCard(),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Supported Skin Conditions',
                  actionLabel: 'Encyclopedia →',
                  onAction: () => _app.goTab(AppState.tabLibrary),
                ),
                SizedBox(
                  height: 152,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: SkinConditions.all.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _conditionCard(SkinConditions.all[i]),
                  ),
                ),
                const SizedBox(height: 20),
                SectionHeader(
                  title: 'Latest Screening',
                  actionLabel: 'View All',
                  onAction: () => _app.goTab(AppState.tabHistory),
                ),
                _latestCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [BoxShadow(color: AppColors.slate900.op(0.03), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [AppColors.teal600, AppColors.emerald500],
                  ),
                ),
                child: Text(_initials(), style: AppText.display(size: 14, color: Colors.white, weight: FontWeight.w700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Assalam-o-Alaikum, ${_firstName()}',
                        style: AppText.body(size: 11, weight: FontWeight.w500, color: AppColors.slate400)),
                    Text('Skin Health Dashboard', style: AppText.display(size: 16)),
                  ],
                ),
              ),
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _app.goTab(AppState.tabProfile),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: const Icon(Icons.shield_outlined, size: 16, color: AppColors.slate600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _heroCard(),
        ],
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.slate900, AppColors.teal950, AppColors.teal900],
        ),
        boxShadow: [BoxShadow(color: AppColors.slate900.op(0.25), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -40,
            top: -40,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.teal500.op(0.15)),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.teal500.op(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.teal400.op(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(color: AppColors.emerald400, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text('${AppInfo.modelName} CNN Ready',
                            style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.teal200)),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _loading ? '...' : '$_count Saved Scan${_count == 1 ? '' : 's'}',
                    style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.slate300),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Early Skin Screening & Triage', style: AppText.display(size: 18, color: Colors.white)),
              const SizedBox(height: 4),
              Text(
                'Capture or upload a macro photo of a skin spot to get instant AI confidence & dermatologist guidance.',
                style: AppText.body(size: 12, color: AppColors.slate300, height: 1.5),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.teal500,
                    foregroundColor: AppColors.slate950,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: () => _app.goTab(AppState.tabScan),
                  icon: const Icon(Icons.camera_alt_rounded, size: 18),
                  label: Text('Start AI Skin Scan',
                      style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate950)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _uvCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.amber50, AppColors.orange50]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.amber200),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.amber500.op(0.15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.amber400.op(0.5)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.wb_sunny_rounded, size: 15, color: AppColors.amber600),
                Text('UV 8+', style: AppText.body(size: 8, weight: FontWeight.w800, color: AppColors.amber600)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Karachi UV Alert: Very High',
                          style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.amber950)),
                    ),
                    Text('SPF 50+', style: AppText.body(size: 10, weight: FontWeight.w600, color: AppColors.amber700)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'High UV exposure can aggravate pigmentation & eczema. Apply broad-spectrum sunscreen every 2 hours.',
                  style: AppText.body(size: 11, color: AppColors.amber900, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _conditionCard(SkinCondition c) {
    return SizedBox(
      width: 140,
      child: AppCard(
        padding: const EdgeInsets.all(10),
        radius: 18,
        onTap: () => showConditionDetailSheet(context, c),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 62,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.slate100),
              ),
              child: ConditionImage(conditionId: c.id, patternType: c.patternType),
            ),
            const SizedBox(height: 8),
            UrgencyBadge(level: c.urgencyLevel, label: c.urgencyLabel),
            const SizedBox(height: 4),
            Text(c.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate800)),
            Text('Tap for details', style: AppText.body(size: 10, color: AppColors.slate400)),
          ],
        ),
      ),
    );
  }

  Widget _latestCard() {
    if (_loading) {
      return const AppCard(
        radius: 18,
        child: Center(
          child: SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.teal600)),
        ),
      );
    }
    final rec = _latest;
    if (rec == null) {
      return AppCard(
        radius: 18,
        onTap: _openLatest,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('No scans yet. Tap here to start your first AI skin scan.',
                textAlign: TextAlign.center, style: AppText.body(size: 12, color: AppColors.slate400)),
          ),
        ),
      );
    }
    final c = rec.condition;
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.all(14),
      onTap: _openLatest,
      child: Row(
        children: [
          ScanThumbnail(imagePath: rec.imagePath, patternType: c.patternType, size: 48),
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
                Text(
                  '${rec.bodyArea} • ${DateFormat('MMM dd, yyyy • hh:mm a').format(rec.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(size: 10, color: AppColors.slate500),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.slate300, size: 18),
        ],
      ),
    );
  }
}
