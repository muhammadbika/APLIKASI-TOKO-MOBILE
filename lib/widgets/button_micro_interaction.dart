import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class PressScale extends StatefulWidget {
  const PressScale({required this.child, super.key});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (!mounted || _pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _setPressed(true),
    onPointerUp: (_) => _setPressed(false),
    onPointerCancel: (_) => _setPressed(false),
    child: AnimatedScale(
      scale: _pressed ? 0.96 : 1,
      duration: Duration(milliseconds: _pressed ? 90 : 150),
      curve: Curves.easeOutCubic,
      child: widget.child,
    ),
  );
}

abstract final class ButtonFeedback {
  static final _delayedCallbacks = Expando<bool>('delayed button callback');

  static VoidCallback delayedRequired(VoidCallback action) => delayed(action)!;

  static VoidCallback? delayed(VoidCallback? action) {
    if (action == null) return null;
    if (_delayedCallbacks[action] == true) return action;

    var pending = false;
    void callback() {
      if (pending) return;
      pending = true;
      unawaited(HapticFeedback.lightImpact());
      Future<void>.delayed(const Duration(milliseconds: 80), () {
        pending = false;
        action();
      });
    }

    _delayedCallbacks[callback] = true;
    return callback;
  }

  static ValueChanged<T>? delayedValue<T>(ValueChanged<T>? action) {
    if (action == null) return null;
    if (_delayedCallbacks[action] == true) return action;

    var pending = false;
    void callback(T value) {
      if (pending) return;
      pending = true;
      unawaited(HapticFeedback.lightImpact());
      Future<void>.delayed(const Duration(milliseconds: 80), () {
        pending = false;
        action(value);
      });
    }

    _delayedCallbacks[callback] = true;
    return callback;
  }
}
