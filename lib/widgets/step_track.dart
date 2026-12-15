import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum StepPhase { upcoming, active, done }

class StepInfo {
  const StepInfo({
    required this.title,
    required this.icon,
    required this.phase,
  });

  final String title;
  final IconData icon;
  final StepPhase phase;
}

/// Three-step onboarding progress rail.
class StepTrack extends StatelessWidget {
  const StepTrack({super.key, required this.steps});

  final List<StepInfo> steps;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: _accessibilityLabel(),
      child: Column(
        children: [
          Row(
            children: [
              for (var index = 0; index < steps.length; index++) ...[
                _StepDot(index: index, step: steps[index]),
                if (index < steps.length - 1)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: _StepConnector(
                        filled: steps[index].phase == StepPhase.done,
                      ),
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < steps.length; index++)
                Expanded(
                  child: Text(
                    steps[index].title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.sans,
                      fontSize: 12,
                      fontWeight:
                          steps[index].phase == StepPhase.upcoming
                          ? FontWeight.w500
                          : FontWeight.w700,
                      color:
                          steps[index].phase == StepPhase.upcoming
                          ? AppColors.muted
                          : (steps[index].phase == StepPhase.done
                                ? AppColors.accentBright
                                : AppColors.text),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _accessibilityLabel() {
    final parts = <String>[];
    for (var index = 0; index < steps.length; index++) {
      final state = switch (steps[index].phase) {
        StepPhase.done => '已完成',
        StepPhase.active => '进行中',
        StepPhase.upcoming => '未开始',
      };
      parts.add('步骤 ${index + 1} ${steps[index].title} $state');
    }
    return parts.join('，');
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.index, required this.step});

  final int index;
  final StepInfo step;

  @override
  Widget build(BuildContext context) {
    final isDone = step.phase == StepPhase.done;
    final isActive = step.phase == StepPhase.active;
    final color = isDone
        ? AppColors.accentBright
        : (isActive ? AppColors.text : AppColors.muted);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDone
            ? AppColors.accent.withValues(alpha: 0.18)
            : (isActive
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.white.withValues(alpha: 0.035)),
        border: Border.all(
          color: isDone
              ? AppColors.accent.withValues(alpha: 0.65)
              : (isActive
                    ? AppColors.accent.withValues(alpha: 0.55)
                    : Colors.white.withValues(alpha: 0.10)),
          width: isActive ? 1.6 : 1,
        ),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.18),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Icon(
        isDone ? Icons.check_rounded : step.icon,
        size: 18,
        color: color,
      ),
    );
  }
}

class _StepConnector extends StatelessWidget {
  const _StepConnector({required this.filled});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 2,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: LinearGradient(
          colors: filled
              ? [AppColors.accent, AppColors.accentBright]
              : [
                  Colors.white.withValues(alpha: 0.10),
                  Colors.white.withValues(alpha: 0.10),
                ],
        ),
      ),
    );
  }
}
