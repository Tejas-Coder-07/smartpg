import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';

/// Six separate digit boxes backed by one invisible [TextField], so paste,
/// SMS autofill (iOS one-time-code / Android suggestions) and backspace all
/// behave like a normal text field.
class OtpField extends StatefulWidget {
  const OtpField({
    super.key,
    required this.controller,
    this.length = 6,
    this.onCompleted,
    this.hasError = false,
    this.enabled = true,
    this.autofocus = true,
  });

  final TextEditingController controller;
  final int length;
  final ValueChanged<String>? onCompleted;
  final bool hasError;
  final bool enabled;
  final bool autofocus;

  @override
  State<OtpField> createState() => _OtpFieldState();
}

class _OtpFieldState extends State<OtpField> {
  final _focusNode = FocusNode();
  late String _lastText = widget.controller.text;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant OtpField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
      _lastText = widget.controller.text;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  void _onTextChanged() {
    final text = widget.controller.text;
    // The controller also notifies on cursor moves; only react to edits.
    if (text == _lastText) return;
    _lastText = text;
    setState(() {});
    if (text.length == widget.length) widget.onCompleted?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = widget.controller.text;
    final focused = _focusNode.hasFocus;
    final activeIndex = math.min(text.length, widget.length - 1);

    return Semantics(
      label: 'One-time code, ${widget.length} digits',
      child: Stack(
        children: [
          Row(
            children: [
              for (var i = 0; i < widget.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _DigitBox(
                    digit: i < text.length ? text[i] : '',
                    borderColor: widget.hasError
                        ? scheme.error
                        : focused && i == activeIndex
                            ? scheme.primary
                            : i < text.length
                                ? scheme.outline
                                : scheme.outlineVariant,
                    borderWidth:
                        (focused && i == activeIndex) || widget.hasError ? 2 : 1,
                    enabled: widget.enabled,
                  ),
                ),
              ],
            ],
          ),
          // Invisible but tappable and focusable: it receives every
          // keystroke, paste and autofill, and the boxes above mirror it.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                autofocus: widget.autofocus,
                enabled: widget.enabled,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  counterText: '',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DigitBox extends StatelessWidget {
  const _DigitBox({
    required this.digit,
    required this.borderColor,
    required this.borderWidth,
    required this.enabled,
  });

  final String digit;
  final Color borderColor;
  final double borderWidth;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final glass = GlassStyle.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: enabled
              ? [glass.fillTop, glass.fillBottom]
              : [glass.fillBottom, glass.fillBottom],
        ),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: digit.isEmpty
            ? null
            : [
                BoxShadow(
                  color: borderColor.withValues(alpha: 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                  spreadRadius: -4,
                ),
              ],
      ),
      // Each digit pops up out of the box as it's typed.
      child: AnimatedSwitcher(
        duration: still ? Duration.zero : const Duration(milliseconds: 220),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: Text(
          digit,
          key: ValueKey(digit),
          style: theme.textTheme.headlineSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
