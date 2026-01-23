import 'package:flutter/material.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'package:google_fonts/google_fonts.dart';

/// A card widget displaying key metrics and statistics
class OverviewCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const OverviewCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Container(
        padding: Responsive.responsivePadding(context),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Colors.grey[50]!,
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with title and icon
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(
                    Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
                  ),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: color,
                    size: Responsive.isMobile(context) ? 20.0 : Responsive.isTablet(context) ? 24.0 : 28.0,
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.isMobile(context) ? 12.0 : Responsive.isTablet(context) ? 16.0 : 20.0),
            
            // Main value
            Text(
              value,
              style: GoogleFonts.poppins(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: Responsive.responsiveFontSize(context, mobile: 28, tablet: 32, desktop: 36),
              ),
            ),
            SizedBox(height: Responsive.isMobile(context) ? 4.0 : Responsive.isTablet(context) ? 6.0 : 8.0),
            
            // Subtitle
            Text(
              subtitle,
              style: GoogleFonts.poppins(
                color: Colors.grey[500],
                fontSize: Responsive.responsiveFontSize(context, mobile: 12, tablet: 13, desktop: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
