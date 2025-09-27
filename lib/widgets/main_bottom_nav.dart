import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../routes/app_router.dart';

class MainBottomNav extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const MainBottomNav({super.key, required this.currentIndex, this.onTap});

  void _onTap(int index) {
    if (index == currentIndex) return;

    if (onTap != null) {
      onTap!(index);
    } else {
      // Fallback to old navigation behavior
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

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      backgroundColor: Theme.of(context).colorScheme.surface,
      selectedItemColor: Theme.of(context).colorScheme.primary,
      unselectedItemColor: Colors.grey,
      type: BottomNavigationBarType.fixed,
      currentIndex: currentIndex,
      onTap: _onTap,
      selectedLabelStyle: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelStyle: GoogleFonts.poppins(
        fontSize: 12,
        fontWeight: FontWeight.w400,
      ),
      items: [
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/home.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 0
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey,
              BlendMode.srcIn,
            ),
            width: currentIndex == 0 ? 28 : 24,
            height: currentIndex == 0 ? 28 : 24,
          ),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/teambuild.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 1
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey,
              BlendMode.srcIn,
            ),
            width: currentIndex == 1 ? 28 : 24,
            height: currentIndex == 1 ? 28 : 24,
          ),
          label: 'My Team',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/referrals.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 2
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey,
              BlendMode.srcIn,
            ),
            width: currentIndex == 2 ? 28 : 24,
            height: currentIndex == 2 ? 28 : 24,
          ),
          label: 'Referrals',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/profile.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 3
                  ? Theme.of(context).colorScheme.primary
                  : Colors.grey,
              BlendMode.srcIn,
            ),
            width: currentIndex == 3 ? 28 : 24,
            height: currentIndex == 3 ? 28 : 24,
          ),
          label: 'Profile',
        ),
      ],
    );
  }
}
