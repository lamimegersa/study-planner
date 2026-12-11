import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

enum SoftButtonVariant { primary, secondary, subtle, danger }

class SoftButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final SoftButtonVariant variant;
  final bool expand;
  final bool loading;
  final EdgeInsetsGeometry padding;

  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = SoftButtonVariant.primary,
    this.expand = false,
    this.loading = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
  });

  @override
  State<SoftButton> createState() => _SoftButtonState();
}

class _SoftButtonState extends State<SoftButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final enabled = widget.onPressed != null && !widget.loading;

    Color bg;
    Color fg;
    switch (widget.variant) {
      case SoftButtonVariant.primary:
        bg = enabled ? soft.primary : soft.primary.withValues(alpha: 0.45);
        fg = Colors.white;
      case SoftButtonVariant.secondary:
        bg = enabled ? soft.secondary : soft.secondary.withValues(alpha: 0.45);
        fg = Colors.white;
      case SoftButtonVariant.danger:
        bg = enabled ? soft.accentRose : soft.accentRose.withValues(alpha: 0.45);
        fg = Colors.white;
      case SoftButtonVariant.subtle:
        bg = soft.surface;
        fg = enabled ? soft.textPrimary : soft.textMuted;
    }

    final isFilled = widget.variant != SoftButtonVariant.subtle;
    final boxShadows = !enabled
        ? <BoxShadow>[]
        : _pressed
            ? soft.pressedShadows()
            : isFilled
                ? [
                    BoxShadow(
                      color: bg.withValues(alpha: 0.35),
                      offset: const Offset(0, 6),
                      blurRadius: 14,
                    ),
                    ...soft.raisedShadows(blur: 10, offset: 3),
                  ]
                : soft.raisedShadows(blur: 12, offset: 4);

    final content = AnimatedContainer(
      duration: AppConstants.fastAnim,
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFilled ? Colors.white.withValues(alpha: 0.16) : soft.borderSubtle,
        ),
        boxShadow: boxShadows,
      ),
      child: Row(
        mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (widget.loading) ...[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            ),
            const SizedBox(width: 10),
          ] else if (widget.icon != null) ...[
            Icon(widget.icon, size: 18, color: fg),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              widget.label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );

    if (!enabled) return content;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onPressed?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1.0,
        duration: AppConstants.fastAnim,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: content,
        ),
      ),
    );
  }
}
