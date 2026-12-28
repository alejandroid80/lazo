import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Marca un elemento de [DragSelectArea] con su posición en la lista.
class DragSelectItem extends StatelessWidget {
  final int index;
  final Widget child;
  const DragSelectItem({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) => MetaData(metaData: this, child: child);
}

/// Selección múltiple con una pulsación larga y arrastre.
///
/// Envuelve una lista o cuadrícula cuyos elementos son [DragSelectItem]. Al
/// acercar el dedo a un borde, la lista se desplaza sola.
class DragSelectArea extends StatefulWidget {
  final ScrollController controller;
  final bool enabled;

  /// Empieza el gesto sobre el elemento indicado.
  final ValueChanged<int> onStart;

  /// El gesto abarca ahora desde el elemento inicial hasta el indicado.
  final ValueChanged<int> onUpdate;
  final Widget child;

  const DragSelectArea({
    super.key,
    required this.controller,
    required this.onStart,
    required this.onUpdate,
    required this.child,
    this.enabled = true,
  });

  @override
  State<DragSelectArea> createState() => _DragSelectAreaState();
}

class _DragSelectAreaState extends State<DragSelectArea> {
  static const double _edge = 72;
  static const double _maxStep = 14;
  static const _tick = Duration(milliseconds: 16);

  Timer? _scrollTimer;
  Offset? _position;
  int? _current;

  @override
  void dispose() {
    _scrollTimer?.cancel();
    super.dispose();
  }

  /// Elemento bajo [local]; fuera de la zona visible se usa el borde.
  int? _indexAt(Offset local) {
    final box = context.findRenderObject()! as RenderBox;
    final inside = Offset(
      local.dx.clamp(1, box.size.width - 1),
      local.dy.clamp(1, box.size.height - 1),
    );
    final result = BoxHitTestResult();
    box.hitTest(result, position: inside);
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderMetaData && target.metaData is DragSelectItem) {
        return (target.metaData as DragSelectItem).index;
      }
    }
    return null;
  }

  void _start(LongPressStartDetails details) {
    final index = _indexAt(details.localPosition);
    if (index == null) return;
    _position = details.localPosition;
    _current = index;
    HapticFeedback.selectionClick();
    widget.onStart(index);
    _scrollTimer = Timer.periodic(_tick, (_) => _autoScroll());
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (_current == null) return;
    _position = details.localPosition;
    _update();
  }

  void _update() {
    final index = _indexAt(_position!);
    if (index == null || index == _current) return;
    _current = index;
    widget.onUpdate(index);
  }

  void _autoScroll() {
    final height = (context.findRenderObject()! as RenderBox).size.height;
    final y = _position!.dy;
    final double depth;
    if (y < _edge) {
      depth = (y - _edge) / _edge;
    } else if (y > height - _edge) {
      depth = (y - (height - _edge)) / _edge;
    } else {
      return;
    }
    final scroll = widget.controller.position;
    final target = (scroll.pixels + depth.clamp(-1.0, 1.0) * _maxStep).clamp(
      scroll.minScrollExtent,
      scroll.maxScrollExtent,
    );
    if (target != scroll.pixels) scroll.jumpTo(target);
    _update();
  }

  void _stop() {
    _scrollTimer?.cancel();
    _scrollTimer = null;
    _position = null;
    _current = null;
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    return GestureDetector(
      onLongPressStart: enabled ? _start : null,
      onLongPressMoveUpdate: enabled ? _move : null,
      onLongPressEnd: enabled ? (_) => _stop() : null,
      onLongPressCancel: enabled ? _stop : null,
      child: widget.child,
    );
  }
}
