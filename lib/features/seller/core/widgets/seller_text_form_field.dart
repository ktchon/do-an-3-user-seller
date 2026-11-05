import 'package:flutter/material.dart';
import 'package:shop_app/utils/constants/colors.dart';

class SellerTextFormField extends StatelessWidget {
  const SellerTextFormField({
    super.key,
    required this.controller,
    required this.labelText,
    required this.prefixIcon,
    this.enabled = true,
    this.keyboardType = TextInputType.text,
    this.textCapitalization = TextCapitalization.none,
    this.minLines = 1,
    this.maxLines = 1,
    this.alignLabelWithHint = false,
    this.validator,
    this.onChanged,
  });

  final TextEditingController controller;
  final String labelText;
  final IconData prefixIcon;
  final bool enabled;
  final TextInputType keyboardType;
  final TextCapitalization textCapitalization;
  final int minLines;
  final int maxLines;
  final bool alignLabelWithHint;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      minLines: minLines,
      maxLines: maxLines,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(
        labelText: labelText,
        prefixIcon: Icon(prefixIcon),
        alignLabelWithHint: alignLabelWithHint,
        filled: true,
        fillColor: TColors.primaryBackgroundSeller,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: TColors.primarySeller),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: TColors.primarySeller, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: TColors.primaryBackgroundSeller),
        ),
      ),
    );
  }
}
