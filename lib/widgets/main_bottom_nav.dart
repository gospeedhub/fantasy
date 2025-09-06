import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/theme.dart';
import '../routes/app_router.dart';

class MainBottomNav extends StatelessWidget {
  final int currentIndex;
  const MainBottomNav({super.key, required this.currentIndex});

  void _onTap(int index) {
    if (index == currentIndex) return;

    switch (index) {
      case 0:
        Get.offAllNamed(AppRoutes.home);
        break;
      case 1:
        Get.snackbar('info', 'leagues comming soon');
        // Get.offAllNamed(AppRoutes.league);
        break;
      case 2:
        // Check if user has a team, if yes go to management, if no go to team builder
        Get.offAllNamed(AppRoutes.teamManagement);
        break;
      case 3:
        Get.offAllNamed(AppRoutes.referralStats);
        break;
      case 4:
        Get.offAllNamed(AppRoutes.profile);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      backgroundColor: Colors.white,
      selectedItemColor: AppTheme.accentColor,
      unselectedItemColor: Colors.black54,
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
              currentIndex == 0 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: currentIndex == 0 ? 28 : 24,
            height: currentIndex == 0 ? 28 : 24,
          ),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/leagues.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 1 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: currentIndex == 1 ? 28 : 24,
            height: currentIndex == 1 ? 28 : 24,
          ),
          label: 'Leagues',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/teambuild.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 2 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: currentIndex == 2 ? 28 : 24,
            height: currentIndex == 2 ? 28 : 24,
          ),
          label: 'My Team',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/referrals.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 3 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: currentIndex == 3 ? 28 : 24,
            height: currentIndex == 3 ? 28 : 24,
          ),
          label: 'Referrals',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/profile.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 4 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: currentIndex == 4 ? 28 : 24,
            height: currentIndex == 4 ? 28 : 24,
          ),
          label: 'Profile',
        ),
      ],
    );
  }
}
