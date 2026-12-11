import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

class SoftCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? color;
  final bool selected;
  final BorderSide? border;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = 22,
    this.onTap,
    this.color,
    this.selected = false,
    this.border,
  });

  @override
  State<SoftCard> createState() => _SoftCardState();
}

class _SoftCardState extends State<SoftCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onTap == null) return;
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final soft = context.soft;
    final bg = widget.color ?? soft.surface;
    final effectiveBorder = widget.border ??
        (widget.selected
            ? BorderSide(color: soft.primary, width: 1.8)
            : BorderSide(color: soft.borderSubtle, width: 1));

    final cardBody = AnimatedContainer(
      duration: AppConstants.fastAnim,
      curve: Curves.easeOutCubic,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.fromBorderSide(effectiveBorder),
        boxShadow: _pressed ? soft.pressedShadows() : soft.raisedShadows(),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: widget.child,
      ),
    );

    if (widget.onTap == null) return cardBody;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) {
        _setPressed(false);
        widget.onTap?.call();
      },
      onTapCancel: () => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: AppConstants.fastAnim,
        curve: Curves.easeOut,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: cardBody,
        ),
      ),
    );
  }
}
