import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
        Get.offAllNamed(AppRoutes.league);
        break;
      case 2:
        Get.offAllNamed(AppRoutes.teamBuilder);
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
      items: [
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/home.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 0 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: 24,
            height: 24,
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
            width: 24,
            height: 24,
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
            width: 24,
            height: 24,
          ),
          label: 'Team Builder',
        ),
        BottomNavigationBarItem(
          icon: SvgPicture.asset(
            'lib/assets/svgs/referrals.svg',
            colorFilter: ColorFilter.mode(
              currentIndex == 3 ? AppTheme.accentColor : Colors.black54,
              BlendMode.srcIn,
            ),
            width: 24,
            height: 24,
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
            width: 24,
            height: 24,
          ),
          label: 'Profile',
        ),
      ],
    );
  }
}
