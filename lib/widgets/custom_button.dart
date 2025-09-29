import 'package:flutter/material.dart';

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
        (icon != null ? Icon(icon, size: iconSize ?? 24) : const SizedBox());

    return isOutlined
        ? OutlinedButton.icon(
            icon: iconWidget,
            label: Text(
              text,
              style: TextStyle(
                color: textColor ?? Theme.of(context).colorScheme.primary,
              ),
            ),
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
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
              style: textColor != null ? TextStyle(color: textColor) : null,
            ),
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor:
                  backgroundColor ?? Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
  }
}
