import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Form input per DESIGN.md: white fill, 12px radius, faint burgundy border,
/// Deep Burgundy stroke + 3px halo on focus, Warm Gray placeholder.
class CouplionTextField extends StatefulWidget {
  const CouplionTextField({
    super.key,
    this.label,
    this.labelStyle,
    this.labelTrailing,
    this.hint,
    this.controller,
    this.focusNode,
    this.prefixIcon,
    this.prefixText,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.initialValue,
  });

  final String? label;
  final TextStyle? labelStyle;
  final Widget? labelTrailing;
  final String? hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final IconData? prefixIcon;
  final String? prefixText;
  final Widget? suffix;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? initialValue;

  @override
  State<CouplionTextField> createState() => _CouplionTextFieldState();
}

class _CouplionTextFieldState extends State<CouplionTextField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController(text: widget.initialValue);
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() => _focused = _focus.hasFocus);

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = AnimatedContainer(
      duration: AppDurations.fast,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(
          color: _focused ? AppColors.deepBurgundy : AppColors.inputBorder,
          width: _focused ? 1.2 : 1,
        ),
        boxShadow: _focused ? [...AppShadows.focusHalo, ...AppShadows.level1] : AppShadows.level1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          if (widget.prefixIcon != null) ...[
            Icon(widget.prefixIcon, size: 20, color: AppColors.outline),
            const SizedBox(width: 10),
          ],
          if (widget.prefixText != null) ...[
            Text(widget.prefixText!, style: AppText.bodyMd.c(AppColors.secondary).w(FontWeight.w500)),
            const SizedBox(width: 2),
          ],
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              obscureText: widget.obscureText,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              autofillHints: widget.autofillHints,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              style: AppText.bodyMd.c(AppColors.onSurface),
              obscuringCharacter: '•',
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: AppText.bodyMd.c(AppColors.warmGray),
              ),
            ),
          ),
          if (widget.suffix != null) ...[const SizedBox(width: 8), widget.suffix!],
        ],
      ),
    );

    if (widget.label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label!,
                  style: widget.labelStyle ?? AppText.labelMd.c(AppColors.onSurfaceVariant),
                ),
              ),
              if (widget.labelTrailing != null) widget.labelTrailing!,
            ],
          ),
        ),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}

/// Compact dropdown pill styled like the inputs (used for date of birth).
class CouplionDropdown<T> extends StatelessWidget {
  const CouplionDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T) itemLabel;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Text(label, style: AppText.labelSm.c(AppColors.onSurfaceVariant)),
        ),
        Container(
          height: 44,
          padding: const EdgeInsets.only(left: 12, right: 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(color: AppColors.inputBorder),
            boxShadow: AppShadows.level1,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              borderRadius: BorderRadius.circular(AppRadius.input),
              dropdownColor: AppColors.surfaceContainerLowest,
              icon: const Icon(Icons.expand_more_rounded, color: AppColors.outlineVariant, size: 20),
              style: AppText.bodySm.c(AppColors.onSurface),
              items: [
                for (final item in items)
                  DropdownMenuItem<T>(value: item, child: Text(itemLabel(item))),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}
