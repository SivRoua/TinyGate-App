import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.height = 56,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.48,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.28),
                      blurRadius: 26,
                      spreadRadius: -4,
                      offset: const Offset(0, 12),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Material(
              color: Colors.transparent,
              child: Ink(
                height: height,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF5EEAD4),
                      AppColors.accentBright,
                      AppColors.accent,
                    ],
                  ),
                ),
                child: InkWell(
                  onTap: enabled ? onPressed : null,
                  splashColor: Colors.black.withValues(alpha: 0.08),
                  highlightColor: Colors.black.withValues(alpha: 0.04),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (loading)
                          const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              valueColor: AlwaysStoppedAnimation(
                                AppColors.onAccent,
                              ),
                            ),
                          )
                        else if (icon != null)
                          Icon(icon, size: 20, color: AppColors.onAccent),
                        if (loading || icon != null) const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.sans,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.1,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.loading = false,
    this.height = 52,
    this.accent = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final color = accent ? AppColors.accentBright : AppColors.text;
    final borderColor = accent
        ? AppColors.accent.withValues(alpha: 0.45)
        : Colors.white.withValues(alpha: 0.16);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: height,
              decoration: BoxDecoration(
                color: accent
                    ? AppColors.accent.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.055),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: InkWell(
                onTap: enabled ? onPressed : null,
                borderRadius: BorderRadius.circular(16),
                splashColor: color.withValues(alpha: 0.10),
                highlightColor: Colors.white.withValues(alpha: 0.04),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (loading)
                        SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation(color),
                          ),
                        )
                      else if (icon != null)
                        Icon(icon, size: 20, color: color),
                      if (loading || icon != null) const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTypography.sans,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.size = 46,
    this.active = false,
    this.darkScaffold = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final bool active;
  final bool darkScaffold;

  @override
  Widget build(BuildContext context) {
    final background = active
        ? AppColors.accent.withValues(alpha: 0.20)
        : (darkScaffold
              ? Colors.black.withValues(alpha: 0.42)
              : Colors.white.withValues(alpha: 0.07));
    final borderColor = active
        ? AppColors.accent.withValues(alpha: 0.55)
        : Colors.white.withValues(alpha: 0.14);
    final foreground = active ? AppColors.accentBright : AppColors.text;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: size,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: InkWell(
                onTap: onPressed,
                borderRadius: BorderRadius.circular(16),
                splashColor: foreground.withValues(alpha: 0.12),
                child: Icon(icon, size: 22, color: foreground),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
