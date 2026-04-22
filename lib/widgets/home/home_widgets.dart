import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';

/// Reusable points grid item widget
class PointsGridItem extends StatelessWidget {
  final String label;
  final String value;
  final bool isLarge;

  const PointsGridItem({
    super.key,
    required this.label,
    required this.value,
    required this.isLarge,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            color: Colors.white.withOpacity(0.9),
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 2.0
              : Responsive.isTablet(context)
              ? 4.0
              : 6.0,
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: isLarge ? 20 : 14,
              tablet: isLarge ? 22 : 15,
              desktop: isLarge ? 24 : 16,
            ),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

/// Reusable action button widget
class ActionButton extends StatelessWidget {
  final String text;
  final IconData icon;
  final VoidCallback onTap;
  final Color? backgroundColor;
  final Color? textColor;

  const ActionButton({
    super.key,
    required this.text,
    required this.icon,
    required this.onTap,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = backgroundColor ?? Colors.white;
    final txtColor = textColor ?? AppTheme.primaryColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        // center content
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context) ? 12.0 : 16.0,
          vertical: Responsive.isMobile(context) ? 8.0 : 10.0,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
        ),
        // Use FittedBox to scale down content if it's too wide for the button
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                text,
                style: GoogleFonts.poppins(
                  color: txtColor,
                  fontSize: Responsive.responsiveFontSize(
                    context,
                    mobile: 13,
                    tablet: 14,
                    desktop: 15,
                  ),
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(width: 6),
              Icon(
                icon,
                color: txtColor,
                size: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 18.0
                    : 20.0,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable quick card widget
class QuickCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const QuickCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate dynamic height to ensure subtitle is fully visible
    final iconSize = Responsive.isMobile(context)
        ? 28.0
        : Responsive.isTablet(context)
        ? 32.0
        : 36.0;
    final cardPadding = Responsive.isMobile(context)
        ? 16.0
        : Responsive.isTablet(context)
        ? 20.0
        : 24.0;
    final spacing1 = Responsive.isMobile(context)
        ? 8.0
        : Responsive.isTablet(context)
        ? 10.0
        : 12.0;
    final spacing2 = Responsive.isMobile(context)
        ? 4.0
        : Responsive.isTablet(context)
        ? 6.0
        : 8.0;
    final titleFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 16,
      tablet: 17,
      desktop: 18,
    );
    final subtitleFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 12,
      tablet: 13,
      desktop: 14,
    );

    final textScaleFactor = MediaQuery.of(context).textScaleFactor;

    // Estimate text heights (approximate line height is 1.3 * fontSize)
    final titleHeight = titleFontSize * 1.3 * textScaleFactor;
    final subtitleHeight =
        subtitleFontSize * 1.3 * 2 * textScaleFactor; // 2 lines for subtitle

    // Calculate total needed height
    final calculatedHeight =
        (cardPadding * 2) + // top and bottom padding
        iconSize + // icon
        spacing1 + // spacing after icon
        titleHeight + // title
        spacing2 + // spacing after title
        subtitleHeight; // subtitle (2 lines)

    // Use calculated height with buffer
    final finalHeight = calculatedHeight + 12;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: finalHeight,
        padding: EdgeInsets.all(cardPadding),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? color.withOpacity(0.15)
              : color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? color.withOpacity(0.4)
                : color.withOpacity(0.25),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: iconSize),
            SizedBox(height: spacing1),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: titleFontSize,
              ),
            ),
            SizedBox(height: spacing2),
            Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: subtitleFontSize,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.visible,
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable action card widget
class ActionCard extends StatelessWidget {
  final double height;
  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const ActionCard({
    super.key,
    required this.height,
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate dynamic height based on content
    final iconSize = Responsive.isMobile(context)
        ? 24.0
        : Responsive.isTablet(context)
        ? 28.0
        : 32.0;
    final iconPadding = Responsive.isMobile(context)
        ? 10.0
        : Responsive.isTablet(context)
        ? 12.0
        : 14.0;
    final cardPadding = Responsive.isMobile(context)
        ? 16.0
        : Responsive.isTablet(context)
        ? 20.0
        : 24.0;
    final spacing1 = Responsive.isMobile(context)
        ? 10.0
        : Responsive.isTablet(context)
        ? 12.0
        : 14.0;
    final spacing2 = Responsive.isMobile(context)
        ? 4.0
        : Responsive.isTablet(context)
        ? 6.0
        : 8.0;
    final titleFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 16,
      tablet: 17,
      desktop: 18,
    );
    final subtitleFontSize = Responsive.responsiveFontSize(
      context,
      mobile: 14,
      tablet: 15,
      desktop: 16,
    );

    final textScaleFactor = MediaQuery.of(context).textScaleFactor;

    // Estimate text heights (approximate line height is 1.3 * fontSize for better spacing)
    final titleHeight = titleFontSize * 1.3 * textScaleFactor;
    final subtitleHeight =
        subtitleFontSize * 1.3 * 2 * textScaleFactor; // 2 lines max

    // Calculate total needed height
    final calculatedHeight =
        (cardPadding * 2) + // top and bottom padding
        (iconPadding * 2) +
        iconSize + // icon container
        spacing1 + // spacing after icon
        titleHeight + // title
        spacing2 + // spacing after title
        subtitleHeight; // subtitle (2 lines)

    // Use the larger of provided height or calculated height, with some buffer
    final finalHeight = (calculatedHeight > height
        ? calculatedHeight + 40
        : height + 30);

    return SizedBox(
      width: width,
      height: finalHeight,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: EdgeInsets.all(cardPadding),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.black.withOpacity(0.3)
                    : Theme.of(context).colorScheme.shadow.withOpacity(0.08),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(
              color: Theme.of(context).brightness == Brightness.dark
                  ? color.withOpacity(0.3)
                  : color.withOpacity(0.18),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(iconPadding),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? color.withOpacity(0.2)
                      : color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: iconSize),
              ),
              SizedBox(height: spacing1),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  fontSize: titleFontSize,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              SizedBox(height: spacing2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: subtitleFontSize,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.visible,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
