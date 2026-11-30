import 'package:flutter/material.dart';

import '../data/conditions_data.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/skin_pattern.dart';
import '../widgets/condition_detail_sheet.dart';

/// Screen 5: Skin condition encyclopedia.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _search = TextEditingController();
  String _filter = 'all';

  static const List<(String, String)> _filters = [
    ('all', 'All (6)'),
    ('routine', 'Routine Care'),
    ('prompt', 'Doctor Visit'),
    ('urgent', 'High Priority'),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<SkinCondition> get _filtered {
    final q = _search.text.trim().toLowerCase();
    return SkinConditions.all.where((c) {
      final matchesSearch = q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.shortName.toLowerCase().contains(q) ||
          c.category.toLowerCase().contains(q) ||
          c.description.toLowerCase().contains(q);
      final matchesFilter = _filter == 'all' || c.urgencyLevel == _filter;
      return matchesSearch && matchesFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text('Skin Encyclopedia', style: AppText.display(size: 18)),
          Text('Clinical reference guide for AI-supported conditions',
              style: AppText.body(size: 11, color: AppColors.slate500)),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            style: AppText.body(size: 12, color: AppColors.slate800),
            decoration: InputDecoration(
              hintText: 'Search acne, eczema, ringworm, mole...',
              prefixIcon: const Icon(Icons.search_rounded, size: 18, color: AppColors.slate400),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.slate400),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final f = _filters[i];
                return PillButton(
                  label: f.$2,
                  selected: _filter == f.$1,
                  onTap: () => setState(() => _filter = f.$1),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            AppCard(
              radius: 18,
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text('No skin conditions match your filter.',
                    style: AppText.body(size: 12, color: AppColors.slate400)),
              ),
            )
          else
            ...items.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  radius: 18,
                  padding: const EdgeInsets.all(14),
                  onTap: () => showConditionDetailSheet(context, c),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 56,
                          height: 56,
                          child: ConditionImage(conditionId: c.id, patternType: c.patternType),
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
                                  child: Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.body(size: 12, weight: FontWeight.w700, color: AppColors.slate900),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                UrgencyBadge(level: c.urgencyLevel, label: c.urgencyLabel),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              c.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(size: 11, color: AppColors.slate500, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
