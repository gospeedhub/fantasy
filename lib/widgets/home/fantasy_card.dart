import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../utils/responsive.dart';

/// Reusable fantasy card widget for welcome carousel
class FantasyCard extends StatelessWidget {
  final String bgImage;
  final String title;
  final String subtitle;
  final String location;
  final String dateRange;
  final Color accentColor;
  final VoidCallback? onTap;
  final String? buttonText;
  final VoidCallback? onButtonTap;

  const FantasyCard({
    super.key,
    required this.bgImage,
    required this.title,
    required this.subtitle,
    required this.location,
    required this.dateRange,
    required this.accentColor,
    this.onTap,
    this.buttonText,
    this.onButtonTap,
  });

  @override
  Widget build(BuildContext context) {
    // On desktop/tablet: edge-to-edge (no border radius), on mobile: with border radius
    final isDesktopTablet =
        Responsive.isDesktop(context) || Responsive.isTablet(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: isDesktopTablet
            ? BorderRadius.zero
            : BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: isDesktopTablet
            ? BorderRadius.zero
            : BorderRadius.circular(20),
        child: Stack(
          children: [
            // Background Image
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(bgImage),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            // Dark Gradient Overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.4),
                    Colors.black.withOpacity(0.8),
                  ],
                ),
              ),
            ),
            // Main Content
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal:
                    (Responsive.isDesktop(context) ||
                        Responsive.isTablet(context))
                    ? (Responsive.isTablet(context) ? 24.0 : 32.0)
                    : Responsive.responsivePadding(context).left,
                vertical: Responsive.responsivePadding(context).top,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Main Title
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 20,
                              tablet: 22,
                              desktop: 24,
                            ),
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),
                  // Subtitle
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: Responsive.responsiveFontSize(
                        context,
                        mobile: 13,
                        tablet: 16,
                        desktop: 17,
                      ),
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.5),
                          blurRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: Responsive.isMobile(context)
                        ? 16.0
                        : Responsive.isTablet(context)
                        ? 20.0
                        : 24.0,
                  ),
                  // Location Info Only
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        color: accentColor,
                        size: Responsive.isMobile(context)
                            ? 16.0
                            : Responsive.isTablet(context)
                            ? 18.0
                            : 20.0,
                      ),
                      SizedBox(
                        width: Responsive.isMobile(context)
                            ? 6.0
                            : Responsive.isTablet(context)
                            ? 8.0
                            : 10.0,
                      ),
                      Expanded(
                        child: Text(
                          location,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 12,
                              tablet: 13,
                              desktop: 14,
                            ),
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Transparent Button (only clickable part)
            if (buttonText != null && onButtonTap != null)
              Positioned(
                bottom: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
                right: Responsive.isMobile(context)
                    ? 16.0
                    : Responsive.isTablet(context)
                    ? 20.0
                    : 24.0,
                child: GestureDetector(
                  onTap: onButtonTap,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: Responsive.isMobile(context)
                          ? 16.0
                          : Responsive.isTablet(context)
                          ? 20.0
                          : 24.0,
                      vertical: Responsive.isMobile(context)
                          ? 10.0
                          : Responsive.isTablet(context)
                          ? 12.0
                          : 14.0,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: accentColor.withOpacity(0.8),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      buttonText!,
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 14,
                          tablet: 15,
                          desktop: 16,
                        ),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
