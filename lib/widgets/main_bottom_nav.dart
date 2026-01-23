import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/responsive.dart';
import '../routes/app_router.dart';

/// Responsive bottom navigation bar
/// Mobile: normal BottomNavigationBar full width
/// Tablet/Desktop: centered row of buttons, constrained width
class MainBottomNav extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const MainBottomNav({super.key, required this.currentIndex, this.onTap});

  void _onTap(int index) {
    if (index == currentIndex) return;
    if (onTap != null) {
      onTap!(index);
    } else {
      switch (index) {
        case 0:
          Get.offAllNamed(AppRoutes.home);
          break;
        case 1:
          Get.offAllNamed(AppRoutes.teamManagement);
          break;
        case 2:
          Get.offAllNamed(AppRoutes.referralStats);
          break;
        case 3:
          Get.offAllNamed(AppRoutes.profile);
          break;
      }
    }
  }

  double _iconSize(BuildContext context, int index) {
    final selected = currentIndex == index;
    if (Responsive.isMobile(context)) return selected ? 28 : 24;
    if (Responsive.isTablet(context)) return selected ? 30 : 26;
    return selected ? 32 : 28;
  }

  double _navHeight(BuildContext context) {
    if (Responsive.isMobile(context)) return 60;
    if (Responsive.isTablet(context)) return 70;
    return 80;
  }

  Widget _buildNavButton(BuildContext context,
      {required int index,
      required String asset,
      required String label}) {
    final color =
        currentIndex == index ? Theme.of(context).colorScheme.primary : Colors.grey;
    return InkWell(
      onTap: () => _onTap(index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            asset,
            width: _iconSize(context, index),
            height: _iconSize(context, index),
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: Responsive.responsiveFontSize(
                context,
                mobile: 12,
                tablet: 13,
                desktop: 14,
              ),
              fontWeight:
                  currentIndex == index ? FontWeight.w600 : FontWeight.w400,
              color: color,
            ),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Mobile: normal BottomNavigationBar
    if (Responsive.isMobile(context)) {
      return SafeArea(
        top: false,
        child: BottomNavigationBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          selectedItemColor: Theme.of(context).colorScheme.primary,
          unselectedItemColor: Colors.grey,
          type: BottomNavigationBarType.fixed,
          currentIndex: currentIndex,
          onTap: _onTap,
          selectedLabelStyle: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.w400,
          ),
          items: [
            BottomNavigationBarItem(
                icon: SvgPicture.asset(
                  'lib/assets/svgs/home.svg',
                  width: _iconSize(context, 0),
                  height: _iconSize(context, 0),
                  colorFilter: ColorFilter.mode(
                    currentIndex == 0
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    BlendMode.srcIn,
                  ),
                ),
                label: 'Home'),
            BottomNavigationBarItem(
                icon: SvgPicture.asset(
                  'lib/assets/svgs/teambuild.svg',
                  width: _iconSize(context, 1),
                  height: _iconSize(context, 1),
                  colorFilter: ColorFilter.mode(
                    currentIndex == 1
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    BlendMode.srcIn,
                  ),
                ),
                label: 'My Team'),
            BottomNavigationBarItem(
                icon: SvgPicture.asset(
                  'lib/assets/svgs/referrals.svg',
                  width: _iconSize(context, 2),
                  height: _iconSize(context, 2),
                  colorFilter: ColorFilter.mode(
                    currentIndex == 2
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    BlendMode.srcIn,
                  ),
                ),
                label: 'Referrals'),
            BottomNavigationBarItem(
                icon: SvgPicture.asset(
                  'lib/assets/svgs/profile.svg',
                  width: _iconSize(context, 3),
                  height: _iconSize(context, 3),
                  colorFilter: ColorFilter.mode(
                    currentIndex == 3
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey,
                    BlendMode.srcIn,
                  ),
                ),
                label: 'Profile'),
          ],
        ),
      );
    }

    // Tablet/Desktop: custom centered row
    return Container(
      alignment: Alignment.bottomCenter,
      height: _navHeight(context),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        width: Responsive.maxContentWidth(context),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavButton(context,
                index: 0, asset: 'lib/assets/svgs/home.svg', label: 'Home'),
            _buildNavButton(context,
                index: 1, asset: 'lib/assets/svgs/teambuild.svg', label: 'My Team'),
            _buildNavButton(context,
                index: 2, asset: 'lib/assets/svgs/referrals.svg', label: 'Referrals'),
            _buildNavButton(context,
                index: 3, asset: 'lib/assets/svgs/profile.svg', label: 'Profile'),
          ],
        ),
      ),
    );
  }
}
