import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../services/sfx.dart';

/// Plays a click ([Sfx.tap]) whenever something tappable is tapped anywhere
/// in [child]: buttons, cards, tiles, chips, keys. Finds out what was tapped
/// from the tap information every tappable widget carries (the same one
/// screen readers use), so no screen needs its own code. Scrolls, long
/// presses and taps on empty space stay quiet.
class TapSounds extends StatefulWidget {
  const TapSounds({super.key, required this.child});

  final Widget child;

  @override
  State<TapSounds> createState() => _TapSoundsState();
}

class _TapSoundsState extends State<TapSounds> {
  /// Fingers down: where and when, by pointer id.
  final _downs = <int, (Offset, Duration)>{};

  static const _slop = 18.0;
  static const _maxPress = Duration(milliseconds: 600);

  void _up(PointerUpEvent event) {
    final down = _downs.remove(event.pointer);
    if (down == null) return;
    final (at, time) = down;
    if ((event.position - at).distance > _slop || event.timeStamp - time > _maxPress) return;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    // The innermost tappable thing under the finger.
    for (final entry in result.path) {
      final target = entry.target;
      final tappable = switch (target) {
        RenderSemanticsGestureHandler(:final onTap) => onTap != null,
        SemanticsAnnotationsMixin(:final properties) => properties.onTap != null,
        _ => false,
      };
      if (!tappable) continue;
      final size = target is RenderBox && target.hasSize ? target.size : Size.zero;
      Sfx.tap(small: size.shortestSide < 64 && size.longestSide < 120);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _downs[e.pointer] = (e.position, e.timeStamp),
      onPointerUp: _up,
      onPointerCancel: (e) => _downs.remove(e.pointer),
      child: widget.child,
    );
  }
}
