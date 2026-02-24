import 'package:flutter/material.dart';
import '../../utils/responsive.dart';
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
  final double? width;
  final bool isLoading;
  final bool showLoadingWithText;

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
    this.width,
    this.isLoading = false,
    this.showLoadingWithText = false,
  });

  @override
  Widget build(BuildContext context) {
    final fontSize = Responsive.responsiveFontSize(
      context,
      mobile: 14,
      tablet: 15,
      desktop: 16,
    );

    final color =
        textColor ??
        (isOutlined ? Theme.of(context).colorScheme.primary : Colors.white);

    final buttonStyle = isOutlined
        ? OutlinedButton.styleFrom(
            minimumSize: Size(width ?? double.infinity, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            side: BorderSide(color: color),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            foregroundColor: color,
          )
        : ElevatedButton.styleFrom(
            minimumSize: Size(width ?? double.infinity, 48),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            backgroundColor:
                backgroundColor ?? Theme.of(context).colorScheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            foregroundColor: Colors.white,
          );

    final widget = (isLoading && !showLoadingWithText)
        ? SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading && showLoadingWithText) ...[
                SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                const SizedBox(width: 12),
              ] else if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: iconSize ?? 24.0, color: color),
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: GoogleFonts.poppins(
                  fontSize: fontSize,
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );

    return isOutlined
        ? OutlinedButton(
            onPressed: isLoading ? null : onPressed,
            style: buttonStyle,
            child: widget,
          )
        : ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: buttonStyle,
            child: widget,
          );
  }
}
