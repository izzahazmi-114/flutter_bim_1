import 'package:flutter/material.dart';

/// Big gradient button for games, with a soft glow that breathes.
class GlowButton extends StatefulWidget {
  const GlowButton({super.key, required this.label, required this.icon, required this.onPressed, required this.colors});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Gradient, left to right; the glow uses the first colour.
  final List<Color> colors;

  @override
  State<GlowButton> createState() => _GlowButtonState();
}

class _GlowButtonState extends State<GlowButton> with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_glow.isAnimating) _glow.repeat(reverse: true);
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final disabled = Theme.of(context).disabledColor;
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, child) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: widget.colors.first.withValues(alpha: 0.25 + 0.3 * _glow.value),
                    blurRadius: 10 + 12 * _glow.value,
                  ),
                ]
              : null,
        ),
        child: child,
      ),
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: enabled ? LinearGradient(colors: widget.colors) : null,
            color: enabled ? null : disabled.withValues(alpha: 0.12),
          ),
          child: InkWell(
            onTap: widget.onPressed,
            child: SizedBox(
              height: 56,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, color: enabled ? Colors.white : disabled),
                  const SizedBox(width: 8),
                  Text(
                    widget.label,
                    style: TextStyle(
                      color: enabled ? Colors.white : disabled,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
