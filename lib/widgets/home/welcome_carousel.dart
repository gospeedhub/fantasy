import 'dart:async';
import 'package:flutter/material.dart';
import 'package:carousel_slider/carousel_slider.dart';
import '../../theme/theme.dart';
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

    return Column(
      children: [
        CarouselSlider(
          carouselController: _carouselController,
          options: CarouselOptions(
            height: 170,
            autoPlay: false,
            enlargeCenterPage: true,
            viewportFraction: 1,
            enableInfiniteScroll: true,
            padEnds: true,
            onPageChanged: (index, reason) {
              setState(() {
                _currentPage = index;
                _carouselInitialized = true;
              });
              _stopAutoSlide();
              _startAutoSlide();
            },
          ),
          items: widget.cardsData.asMap().entries.map((entry) {
            final index = entry.key;
            final cardData = entry.value;

            return Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: FantasyCard(
                  bgImage:
                      cardData['bgImage']?.toString() ??
                      'lib/assets/images/Onscreen/premmier.jpg',
                  title: cardData['title']?.toString() ?? 'Welcome',
                  subtitle: cardData['subtitle']?.toString() ?? 'Get started',
                  location:
                      cardData['location']?.toString() ?? 'Fantasy League',
                  dateRange:
                      cardData['dateRange']?.toString() ?? 'Season 2025/26',
                  accentColor: Color(
                    (cardData['accentColor'] as int?) ?? 0xFFFFD700,
                  ),
                  buttonText: cardData['buttonText']?.toString(),
                  onButtonTap: () {
                    widget.onCardTap(index);
                    _stopAutoSlide();
                    _startAutoSlide();
                  },
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.cardsData.length, (index) {
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: 8,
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
}
