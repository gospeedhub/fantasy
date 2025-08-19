import 'package:flutter/material.dart';
import '../theme/theme.dart';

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
    final Widget iconWidget = leading ??
        (icon != null
            ? Icon(icon, size: iconSize ?? 24)
            : const SizedBox());

    return isOutlined
        ? OutlinedButton.icon(
            icon: iconWidget,
            label: Text(text, style: TextStyle(color: textColor ?? AppTheme.accentColor)),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: textColor ?? AppTheme.accentColor),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              foregroundColor: textColor ?? AppTheme.accentColor,
            ),
          )
        : ElevatedButton.icon(
            icon: iconWidget,
            label: Text(text, style: textColor != null ? TextStyle(color: textColor) : null),
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: backgroundColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
  }
}
