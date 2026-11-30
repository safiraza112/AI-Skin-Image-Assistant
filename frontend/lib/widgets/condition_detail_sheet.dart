import 'package:flutter/material.dart';

import '../data/conditions_data.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'skin_pattern.dart';

/// Bottom sheet with full encyclopedia detail (Library / Home cards).
Future<void> showConditionDetailSheet(BuildContext context, SkinCondition condition) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: AppColors.slate950.op(0.6),
    builder: (sheetContext) => _ConditionDetailSheet(condition: condition),
  );
}

class _ConditionDetailSheet extends StatelessWidget {
  final SkinCondition condition;
  const _ConditionDetailSheet({required this.condition});

  @override
  Widget build(BuildContext context) {
    final s = UrgencyStyle.of(condition.urgencyLevel);
    final maxHeight = MediaQuery.of(context).size.height * 0.85;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: s.badgeBackground, borderRadius: BorderRadius.circular(20)),
                      child: Text(
                        condition.urgencyLabel.toUpperCase(),
                        style: AppText.body(size: 10, weight: FontWeight.w700, color: s.badgeText),
                      ),
                    ),
                    const Spacer(),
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
                const SizedBox(height: 12),
                Container(
                  height: 128,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: ConditionImage(conditionId: condition.id, patternType: condition.patternType),
                ),
                const SizedBox(height: 12),
                Text(condition.name, style: AppText.display(size: 18)),
                const SizedBox(height: 2),
                Text(condition.category,
                    style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.teal700)),
                const SizedBox(height: 8),
                Text(condition.description, style: AppText.body(size: 12, height: 1.55)),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recommended Care & Prevention:',
                          style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.slate800)),
                      const SizedBox(height: 6),
                      ...condition.careTips.map(
                        (t) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(Icons.check_rounded, size: 14, color: AppColors.teal600),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(t, style: AppText.body(size: 11, height: 1.45))),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text('When to see a dermatologist:',
                    style: AppText.body(size: 11, weight: FontWeight.w700, color: AppColors.rose900)),
                const SizedBox(height: 6),
                ...condition.redFlags.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.rose600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(t, style: AppText.body(size: 11, height: 1.45, color: AppColors.rose950)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.teal600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () {
                      AppState.instance.requestSample(condition.id);
                      AppState.instance.goTab(AppState.tabScan);
                      Navigator.of(context).pop();
                    },
                    child: Text('Test This Condition in AI Scanner',
                        style: AppText.body(size: 12, weight: FontWeight.w700, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
