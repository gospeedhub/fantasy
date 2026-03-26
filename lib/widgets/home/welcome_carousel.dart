import 'dart:async';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import 'fantasy_card.dart';

/// Welcome carousel widget with auto-sliding functionality
class WelcomeCarousel extends StatefulWidget {
  final List<Map<String, dynamic>> cardsData;
  final Function(int) onCardTap;

  const WelcomeCarousel({
    super.key,
    required this.cardsData,
    required this.onCardTap,
  });

  @override
  State<WelcomeCarousel> createState() => _WelcomeCarouselState();
}

class _WelcomeCarouselState extends State<WelcomeCarousel> {
  late CarouselSliderController _carouselController;
  Timer? _timer;
  int _currentPage = 0;
  bool _carouselInitialized = false;

  @override
  void initState() {
    super.initState();
    _carouselController = CarouselSliderController();
    _startAutoSlide();
  }

  @override
  void dispose() {
    _stopAutoSlide();
    super.dispose();
  }

  void _startAutoSlide() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted && _carouselInitialized) {
        try {
          _currentPage = (_currentPage + 1) % widget.cardsData.length;
          _carouselController.nextPage(
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut,
          );
        } catch (e) {
          debugPrint(
            '[WARNING] WelcomeCarousel: CarouselSlider not ready - $e',
          );
        }
      }
    });
  }

  void _stopAutoSlide() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Widget build(BuildContext context) {
    // Mark carousel as initialized when build starts
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_carouselInitialized) {
        setState(() {
          _carouselInitialized = true;
        });
      }
    });

    // On desktop/tablet: use larger height for full-width banner effect
    final textScaleFactor = MediaQuery.of(context).textScaleFactor;
    final baseHeight = Responsive.isMobile(context)
        ? 185.0
        : Responsive.isTablet(context)
        ? 220.0
        : 260.0;
    final carouselHeight = baseHeight *
        (textScaleFactor < 1.0
            ? 1.0
            : (textScaleFactor > 1.2 ? textScaleFactor * 0.9 : textScaleFactor));

    return Column(
      children: [
        // Carousel slider - width controlled by parent
        CarouselSlider(
          carouselController: _carouselController,
          options: CarouselOptions(
            height: carouselHeight,
            autoPlay: false,
            enlargeCenterPage: Responsive.isMobile(
              context,
            ), // Only enlarge on mobile
            viewportFraction: 1,
            enableInfiniteScroll: true,
            padEnds: Responsive.isMobile(context), // Only pad ends on mobile
            onPageChanged: (index, reason) {
              setState(() {
                _currentPage = index;
                _carouselInitialized = true;
              });
              _stopAutoSlide();
              _startAutoSlide();
            },
          ),
          items: _buildCarouselItems(context),
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 16.0
              : Responsive.isTablet(context)
              ? 20.0
              : 12.0,
        ),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.cardsData.length, (index) {
            return Container(
              margin: EdgeInsets.symmetric(
                horizontal: Responsive.isMobile(context)
                    ? 4.0
                    : Responsive.isTablet(context)
                    ? 6.0
                    : 8.0,
              ),
              width: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
              height: Responsive.isMobile(context)
                  ? 8.0
                  : Responsive.isTablet(context)
                  ? 10.0
                  : 12.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _currentPage == index
                    ? AppTheme.primaryColor
                    : AppTheme.primaryColor.withOpacity(0.3),
              ),
            );
          }),
        ),
      ],
    );
  }

  /// Build carousel items
  List<Widget> _buildCarouselItems(BuildContext context) {
    return widget.cardsData.asMap().entries.map((entry) {
      final index = entry.key;
      final cardData = entry.value;

      // Use a modest corner radius across devices so parent clipping is consistent
      final isDesktopTablet =
          Responsive.isDesktop(context) || Responsive.isTablet(context);
      final itemRadius = BorderRadius.circular(12);

      return Container(
        decoration: BoxDecoration(
          borderRadius: itemRadius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: Responsive.isMobile(context) ? 15 : 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: itemRadius,
          child: FantasyCard(
            bgImage:
                cardData['bgImage']?.toString() ??
                'lib/assets/images/Onscreen/premmier.jpg',
            title: cardData['title']?.toString() ?? 'Welcome',
            subtitle: cardData['subtitle']?.toString() ?? 'Get started',
            location: cardData['location']?.toString() ?? 'GoSpeed Hub',
            dateRange: cardData['dateRange']?.toString() ?? 'Season 2025/26',
            accentColor: Color((cardData['accentColor'] as int?) ?? 0xFFFFD700),
            buttonText: cardData['buttonText']?.toString(),
            onButtonTap: () {
              widget.onCardTap(index);
              _stopAutoSlide();
              _startAutoSlide();
            },
          ),
        ),
      );
    }).toList();
  }
}
