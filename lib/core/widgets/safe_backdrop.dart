import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../config/app_mode.dart';

/// [BackdropFilter] that is skipped entirely when [kGlassBlur] is off, so
/// phones whose GPU can't draw blur still show the screen.
class SafeBackdrop extends StatelessWidget {
  const SafeBackdrop({super.key, required this.filter, required this.child})
      : _grouped = false;

  const SafeBackdrop.grouped({
    super.key,
    required this.filter,
    required this.child,
  }) : _grouped = true;

  final ui.ImageFilter filter;
  final Widget child;
  final bool _grouped;

  @override
  Widget build(BuildContext context) {
    if (!kGlassBlur) return child;
    return _grouped
        ? BackdropFilter.grouped(filter: filter, child: child)
        : BackdropFilter(filter: filter, child: child);
  }
}
