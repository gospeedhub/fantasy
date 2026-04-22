import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../controllers/home_controller.dart';
import '../../services/home_service.dart';
import '../../services/toast_service.dart';
import './home_widgets.dart';

/// A unified points card adapted from the home screen top section.
/// This widget handles its own state via HomeController and UnifiedPointsService.
class PointsCardWidget extends StatelessWidget {
  final bool isSidebar;

  const PointsCardWidget({super.key, this.isSidebar = false});

  @override
  Widget build(BuildContext context) {
    // Safely ensure HomeController is registered
    if (!Get.isRegistered<HomeController>()) {
      Get.put(HomeController(), permanent: true);
    }

    final controller = Get.find<HomeController>();

    // On desktop/tablet: edge-to-edge with internal padding, on mobile: with padding and border radius
    final isDesktopTablet =
        Responsive.isDesktop(context) || Responsive.isTablet(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: isSidebar
            ? 20.0
            : (isDesktopTablet
                  ? (Responsive.isTablet(context) ? 20.0 : 24.0)
                  : Responsive.responsivePadding(context).horizontal),
        vertical: isSidebar
            ? 16.0
            : (isDesktopTablet
                  ? Responsive.responsiveSpacing(context) * 1.0
                  : Responsive.responsivePadding(context).vertical),
      ),
      decoration: BoxDecoration(
        color: AppTheme.brandBlue,
        borderRadius: BorderRadius.circular(
          isDesktopTablet || isSidebar ? 12 : 16,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandBlue.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() {
        final isLoading = controller.isPointsLoading.value;

        return Column(
          children: [
            // Game Week Title at the top
            _buildWeekTitle(context, controller, isLoading),

            SizedBox(
              height: isSidebar ? 12 : Responsive.responsiveSpacing(context),
            ),

            // Points Row
            Row(
              mainAxisAlignment: isSidebar
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.spaceBetween,
              children: [
                _buildPointsItem(
                  context,
                  controller,
                  isLoading,
                  'Your Points',
                  controller.cachedUserPoints.value,
                  '0',
                ),
                if (isSidebar) const SizedBox(width: 12),
                _buildPointsItem(
                  context,
                  controller,
                  isLoading,
                  isSidebar ? 'Weekly Rank' : 'Weekly Rank',
                  controller.cachedUserRank.value,
                  'Pending',
                ),
                if (isSidebar) const SizedBox(width: 12),
                _buildPointsItem(
                  context,
                  controller,
                  isLoading,
                  isSidebar ? 'Season Rank' : 'Season Rank',
                  controller.cachedUserSeasonRank.value,
                  'Pending',
                ),
              ],
            ),

            SizedBox(
              height: isSidebar ? 12 : Responsive.responsiveSpacing(context),
            ),

            // Divider line
            Container(
              height: 1,
              color: Theme.of(context).colorScheme.surface.withOpacity(0.3),
            ),

            SizedBox(
              height: isSidebar ? 12 : Responsive.responsiveSpacing(context),
            ),

            // Centered action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isSidebar) ...[
                  Expanded(
                    child: ActionButton(
                      text: 'Invite',
                      icon: Icons.share,
                      onTap: () => _sharePoints(),
                      textColor: AppTheme.brandBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ActionButton(
                      text: 'View More',
                      icon: Icons.arrow_forward,
                      onTap: () => Get.toNamed('/points-analysis'),
                      textColor: AppTheme.brandBlue,
                    ),
                  ),
                ] else ...[
                  ActionButton(
                    text: 'Invite',
                    icon: Icons.share,
                    onTap: () => _sharePoints(),
                    textColor: AppTheme.brandBlue,
                  ),
                  const SizedBox(width: 12),
                  ActionButton(
                    text: 'View More',
                    icon: Icons.arrow_forward,
                    onTap: () => Get.toNamed('/points-analysis'),
                    textColor: AppTheme.brandBlue,
                  ),
                ],
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _buildWeekTitle(
    BuildContext context,
    HomeController controller,
    bool isLoading,
  ) {
    final gw = controller.currentGameweek.value;
    final week = gw > 0 ? 'Week $gw' : '';
    
    if (week.isEmpty) {
      return Shimmer.fromColors(
        baseColor: Colors.white.withOpacity(0.4),
        highlightColor: Colors.white.withOpacity(0.8),
        child: Container(
          width: 80,
          height: 20,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }

    return Text(
      week,
      style: GoogleFonts.poppins(
        color: Colors.white,
        fontSize: isSidebar
            ? 15.0
            : Responsive.responsiveFontSize(
                context,
                mobile: 14,
                tablet: 15,
                desktop: 16,
              ),
        fontWeight: FontWeight.bold,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildPointsItem(
    BuildContext context,
    HomeController controller,
    bool isLoading,
    String label,
    String value,
    String defaultValue,
  ) {
    // Independent Shimmer: Only shimmer if the specific value is explicitly not ready ('--' or empty).
    // If we have any data (even cached), we show it silently.
    final bool isValueReady = value != '--' && value.isNotEmpty;

    return Expanded(
      child: !isValueReady
          ? _buildShimmerPointsItem(context, label)
          : PointsGridItem(
              label: label,
              value: value.isNotEmpty ? value : defaultValue,
              isLarge: false,
            ),
    );
  }

  Widget _buildShimmerPointsItem(BuildContext context, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.white.withOpacity(0.8),
          ),
        ),
        const SizedBox(height: 8),
        Shimmer.fromColors(
          baseColor: Colors.white.withOpacity(0.4),
          highlightColor: Colors.white.withOpacity(0.8),
          child: Container(
            width: 40,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    );
  }

  void _sharePoints() async {
    try {
      if (Get.isRegistered<HomeService>()) {
        final homeService = Get.find<HomeService>();
        await homeService.sharePointsInvite();
      } else {
        ToastService.showError('Service not available.');
      }
    } catch (e) {
      ToastService.showError('Couldn\'t share the invite. Try again.');
    }
  }
}
