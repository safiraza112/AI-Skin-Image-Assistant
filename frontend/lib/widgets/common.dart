import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'skin_pattern.dart';

/// Non-intrusive floating snackbar (the prototype's toast).
void showAppSnack(BuildContext context, String message, {bool warning = false, bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final IconData icon = error
      ? Icons.error_outline_rounded
      : warning
          ? Icons.info_outline_rounded
          : Icons.check_circle_rounded;
  final Color iconColor = error
      ? AppColors.rose200
      : warning
          ? AppColors.amber400
          : AppColors.teal400;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: Duration(milliseconds: error ? 4500 : 2600),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        content: Row(
          children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: AppText.body(size: 12, color: Colors.white, weight: FontWeight.w500)),
            ),
          ],
        ),
      ),
    );
}

/// White rounded card with the prototype's subtle border + shadow.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.color = Colors.white,
    this.borderColor = AppColors.slate200,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(color: AppColors.slate900.op(0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(borderRadius: BorderRadius.circular(radius), onTap: onTap, child: content),
    );
  }
}

class UrgencyBadge extends StatelessWidget {
  final String level;
  final String label;
  final double fontSize;
  const UrgencyBadge({super.key, required this.level, required this.label, this.fontSize = 9});

  @override
  Widget build(BuildContext context) {
    final s = UrgencyStyle.of(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: s.badgeBackground,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: s.badgeBorder),
      ),
      child: Text(label, style: AppText.body(size: fontSize, weight: FontWeight.w700, color: s.badgeText)),
    );
  }
}

/// Shows the real photo if available, otherwise the condition illustration.
class ScanThumbnail extends StatelessWidget {
  final String? imagePath;
  final String patternType;
  final double size;
  final double radius;

  const ScanThumbnail({
    super.key,
    required this.imagePath,
    required this.patternType,
    this.size = 56,
    this.radius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final path = imagePath;
    Widget child;
    if (path != null && path.isNotEmpty) {
      child = Image.file(
        File(path),
        fit: BoxFit.cover,
        width: size,
        height: size,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, __, ___) => SkinPatternView(patternType: patternType),
      );
    } else {
      child = SkinPatternView(patternType: patternType);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool caps;

  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction, this.caps = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              caps ? title.toUpperCase() : title,
              style: caps
                  ? AppText.display(size: 11, weight: FontWeight.w700, color: AppColors.slate500)
                  : AppText.display(size: 14, weight: FontWeight.w700, color: AppColors.slate800),
            ),
          ),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: AppText.body(size: 11, weight: FontWeight.w600, color: AppColors.teal600),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small pill used for filters, durations and symptoms.
class PillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color selectedColor;
  final bool outlinedSelected;

  const PillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.selectedColor = AppColors.teal600,
    this.outlinedSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = selected ? (outlinedSelected ? AppColors.teal50 : selectedColor) : Colors.white;
    final Color fg = selected ? (outlinedSelected ? AppColors.teal800 : Colors.white) : AppColors.slate600;
    final Color border = selected ? (outlinedSelected ? AppColors.teal400 : selectedColor) : AppColors.slate200;
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: selected ? fg : AppColors.teal600),
                const SizedBox(width: 6),
              ],
              Text(label, style: AppText.body(size: 11, weight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grey "Medical Disclaimer" box used on report screens.
class DisclaimerBox extends StatelessWidget {
  final String text;
  const DisclaimerBox({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Medical Disclaimer: ',
              style: AppText.body(size: 10, weight: FontWeight.w700, color: AppColors.slate700),
            ),
            TextSpan(text: text, style: AppText.body(size: 10, color: AppColors.slate500, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

/// Teal gradient primary button with loading state.
class GradientButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;

  const GradientButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(colors: [AppColors.teal600, AppColors.emerald600]),
          boxShadow: [
            BoxShadow(color: AppColors.teal600.op(0.3), blurRadius: 14, offset: const Offset(0, 6)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Text(label, style: AppText.body(size: 14, weight: FontWeight.w700, color: Colors.white)),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
