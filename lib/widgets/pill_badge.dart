import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum PillTone { neutral, info, success, warning, danger, violet }

class PillBadge extends StatelessWidget {
  const PillBadge({
    super.key,
    required this.label,
    this.tone = PillTone.neutral,
    this.icon,
    this.showDot = false,
    this.compact = false,
  });

  final String label;
  final PillTone tone;
  final IconData? icon;
  final bool showDot;
  final bool compact;

  static Color colorFor(PillTone tone) {
    return switch (tone) {
      PillTone.neutral => AppColors.muted,
      PillTone.info => AppColors.cyan,
      PillTone.success => AppColors.accentBright,
      PillTone.warning => AppColors.warning,
      PillTone.danger => AppColors.danger,
      PillTone.violet => AppColors.violet,
    };
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.30), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.55),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
          ],
          if (icon != null) ...[
            Icon(icon, size: compact ? 13 : 14, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.sans,
              fontSize: compact ? 11.5 : 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
