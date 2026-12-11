import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

class AnimatedSoftCheckbox extends StatelessWidget {
  final bool checked;
  final VoidCallback onToggle;
  final Color? activeColor;
  final double size;

  const AnimatedSoftCheckbox({
    super.key,
    required this.checked,
    required this.onToggle,
    this.activeColor,
    this.size = 26,
  });

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final color = activeColor ?? soft.primary;

    return GestureDetector(
      onTap: onToggle,
      behavior: HitTestBehavior.opaque,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: AnimatedScale(
            scale: checked ? 1.0 : 0.94,
            duration: AppConstants.fastAnim,
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: AppConstants.fastAnim,
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: checked ? color : soft.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: checked ? color : soft.textMuted.withValues(alpha: 0.45),
                  width: 1.6,
                ),
                boxShadow: checked
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : soft.pressedShadows(),
              ),
              child: AnimatedSwitcher(
                duration: AppConstants.fastAnim,
                transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                child: checked
                    ? const Icon(Icons.check_rounded, key: ValueKey('checked'), size: 17, color: Colors.white)
                    : const SizedBox.shrink(key: ValueKey('unchecked')),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
