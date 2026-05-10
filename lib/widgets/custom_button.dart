import 'package:flutter/material.dart';
import '../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

class CustomButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isOutlined;
  final double? iconSize;
  final Widget? leading;
  final Color? backgroundColor;
  final Color? textColor;

  const CustomButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.isOutlined = false,
    this.iconSize,
    this.leading,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final Widget iconWidget =
        leading ??
        (icon != null ? Icon(icon, size: iconSize ?? 24.0) : const SizedBox());

    final fontSize = Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16);
    
    return isOutlined
        ? OutlinedButton.icon(
            icon: iconWidget,
            label: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                color: textColor ?? Theme.of(context).colorScheme.primary,
              ).copyWith(inherit: false),
            ),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              side: BorderSide(
                color: textColor ?? Theme.of(context).colorScheme.primary,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              foregroundColor:
                  textColor ?? Theme.of(context).colorScheme.primary,
            ),
          )
        : ElevatedButton.icon(
            icon: iconWidget,
            label: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: fontSize,
                color: textColor,
              ).copyWith(inherit: false),
            ),
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              backgroundColor:
                  backgroundColor ?? Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
  }
}
