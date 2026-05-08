import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppFormWidgets {
  static const OutlineInputBorder defaultInputBorder = OutlineInputBorder();

  static InputDecoration inputDecoration(String labelText) {
    return InputDecoration(labelText: labelText, border: defaultInputBorder);
  }

  const AppFormWidgets._();
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.labelText,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String labelText;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      decoration: AppFormWidgets.inputDecoration(labelText),
    );
  }
}

class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    super.key,
    required this.value,
    required this.labelText,
    required this.items,
    required this.onChanged,
    this.selectedItemBuilder,
  });

  final T? value;
  final String labelText;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  /// When set, controls how each option appears when the field is collapsed.
  final DropdownButtonBuilder? selectedItemBuilder;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: AppFormWidgets.inputDecoration(labelText),
      items: items,
      onChanged: onChanged,
      selectedItemBuilder: selectedItemBuilder,
    );
  }
}

class AppSearchableDropdownField<T extends Object> extends StatefulWidget {
  const AppSearchableDropdownField({
    super.key,
    required this.value,
    required this.labelText,
    required this.options,
    required this.optionLabelBuilder,
    required this.onChanged,
    this.enabled = true,
  });

  final T? value;
  final String labelText;
  final List<T> options;
  final String Function(T value) optionLabelBuilder;
  final ValueChanged<T?> onChanged;
  final bool enabled;

  @override
  State<AppSearchableDropdownField<T>> createState() =>
      _AppSearchableDropdownFieldState<T>();
}

class _AppSearchableDropdownFieldState<T extends Object>
    extends State<AppSearchableDropdownField<T>> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: _labelForValue(widget.value),
    );
  }

  @override
  void didUpdateWidget(covariant AppSearchableDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.text = _labelForValue(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _labelForValue(T? value) {
    if (value == null) return '';
    return widget.optionLabelBuilder(value);
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<T>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (!widget.enabled) return Iterable<T>.empty();
        final String query = textEditingValue.text.trim().toLowerCase();
        if (query.isEmpty) return widget.options;
        return widget.options.where((T option) {
          final String label = widget.optionLabelBuilder(option).toLowerCase();
          return label.contains(query);
        });
      },
      displayStringForOption: widget.optionLabelBuilder,
      onSelected: (T option) => widget.onChanged(option),
      fieldViewBuilder:
          (
            BuildContext context,
            TextEditingController textEditingController,
            FocusNode focusNode,
            VoidCallback onFieldSubmitted,
          ) {
            if (textEditingController.text != _controller.text) {
              textEditingController.value = _controller.value;
            }
            return TextField(
              controller: textEditingController,
              focusNode: focusNode,
              enabled: widget.enabled,
              decoration: AppFormWidgets.inputDecoration(widget.labelText),
              onChanged: (String value) {
                if (value.trim().isEmpty) {
                  widget.onChanged(null);
                }
              },
            );
          },
      optionsViewBuilder:
          (
            BuildContext context,
            AutocompleteOnSelected<T> onSelected,
            Iterable<T> options,
          ) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 4,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 240,
                    minWidth: 260,
                  ),
                  child: ListView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (BuildContext context, int index) {
                      final T option = options.elementAt(index);
                      return ListTile(
                        dense: true,
                        title: Text(widget.optionLabelBuilder(option)),
                        onTap: () => onSelected(option),
                      );
                    },
                  ),
                ),
              ),
            );
          },
    );
  }
}
