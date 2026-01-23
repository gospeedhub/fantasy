import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffixIcon; // Add suffix icon support
  final VoidCallback? onSuffixIconPressed; // Add callback for suffix icon

  const CustomTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.maxLength,
    this.onChanged,
    this.onTap,
    this.inputFormatters,
    this.suffixIcon, // Add suffix icon parameter
    this.onSuffixIconPressed, // Add suffix icon callback parameter
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      maxLength: maxLength,
      onChanged: onChanged,
      onTap: onTap,
      inputFormatters: inputFormatters,
      style: GoogleFonts.poppins(
        fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
        ),
        prefixIcon: Icon(
          icon,
          size: 20.0,
        ),
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}
