import 'package:flutter/material.dart';
import '../utils/network_config.dart';
import '../utils/responsive.dart';
import 'package:get/get.dart';
import '../models/scoring_model.dart';
import '../controllers/scoring_controller.dart';
import 'package:google_fonts/google_fonts.dart';

class PlayerCard extends StatelessWidget {
  final String playerId;
  final String playerName;
  final String position;
  final String teamName;
  final String? photoUrl;
  final PlayerMatchStats? matchStats;
  final ScoringResult? scoringResult;
  final VoidCallback? onTap;
  final bool showBreakdown;
  final bool isSelected;

  const PlayerCard({
    Key? key,
    required this.playerId,
    required this.playerName,
    required this.position,
    required this.teamName,
    this.photoUrl,
    this.matchStats,
    this.scoringResult,
    this.onTap,
    this.showBreakdown = false,
    this.isSelected = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final scoringController = Get.find<ScoringController>();

    return Card(
      elevation: isSelected ? 4 : 2,
      color: isSelected
          ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
          : null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: Responsive.responsivePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Player header
              Row(
                children: [
                  // Player photo
                  Container(
                    width: Responsive.isMobile(context)
                        ? 48.0
                        : Responsive.isTablet(context)
                        ? 56.0
                        : 64.0,
                    height: Responsive.isMobile(context)
                        ? 48.0
                        : Responsive.isTablet(context)
                        ? 56.0
                        : 64.0,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.shade200,
                    ),
                    child: ClipOval(
                      child: _getFullPhotoUrl(photoUrl) != null
                          ? Image.network(
                              _getFullPhotoUrl(photoUrl)!,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return _buildInitials(context);
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      value: loadingProgress.expectedTotalBytes !=
                                              null
                                          ? loadingProgress.cumulativeBytesLoaded /
                                              loadingProgress.expectedTotalBytes!
                                          : null,
                                    ),
                                  ),
                                );
                              },
                            )
                          : _buildInitials(context),
                    ),
                  ),
                  SizedBox(
                    width: Responsive.isMobile(context)
                        ? 12.0
                        : Responsive.isTablet(context)
                        ? 16.0
                        : 20.0,
                  ),

                  // Player info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          playerName,
                          style: GoogleFonts.poppins(
                            fontSize: Responsive.responsiveFontSize(
                              context,
                              mobile: 16,
                              tablet: 17,
                              desktop: 18,
                            ),
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(
                          height: Responsive.isMobile(context)
                              ? 4.0
                              : Responsive.isTablet(context)
                              ? 6.0
                              : 8.0,
                        ),
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: Responsive.isMobile(context)
                                    ? 8.0
                                    : Responsive.isTablet(context)
                                    ? 10.0
                                    : 12.0,
                                vertical: Responsive.isMobile(context)
                                    ? 2.0
                                    : Responsive.isTablet(context)
                                    ? 4.0
                                    : 6.0,
                              ),
                              decoration: BoxDecoration(
                                color: scoringController.getPositionColor(
                                  position,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                scoringController.getPositionDisplayName(
                                  position,
                                ),
                                style: GoogleFonts.poppins(
                                  color: Theme.of(context).colorScheme.surface,
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 10,
                                    tablet: 11,
                                    desktop: 12,
                                  ),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: Responsive.isMobile(context)
                                  ? 8.0
                                  : Responsive.isTablet(context)
                                  ? 10.0
                                  : 12.0,
                            ),
                            Expanded(
                              child: Text(
                                teamName,
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 12,
                                    tablet: 13,
                                    desktop: 14,
                                  ),
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Points display
                  if (scoringResult != null)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: Responsive.isMobile(context)
                            ? 12.0
                            : Responsive.isTablet(context)
                            ? 16.0
                            : 20.0,
                        vertical: Responsive.isMobile(context)
                            ? 6.0
                            : Responsive.isTablet(context)
                            ? 8.0
                            : 10.0,
                      ),
                      decoration: BoxDecoration(
                        color: scoringController.getPointsColor(
                          scoringResult!.pointsTotal,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        scoringController.formatPoints(
                          scoringResult!.pointsTotal,
                        ),
                        style: GoogleFonts.poppins(
                          color: Theme.of(context).colorScheme.surface,
                          fontSize: Responsive.responsiveFontSize(
                            context,
                            mobile: 14,
                            tablet: 15,
                            desktop: 16,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),

              // Match stats (if available)
              if (matchStats != null) ...[
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                _buildStatsRow(context, matchStats!),
              ],

              // Scoring breakdown (if available and requested)
              if (showBreakdown && scoringResult != null) ...[
                SizedBox(
                  height: Responsive.isMobile(context)
                      ? 12.0
                      : Responsive.isTablet(context)
                      ? 16.0
                      : 20.0,
                ),
                _buildBreakdownSection(
                  context,
                  scoringResult!,
                  scoringController,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, PlayerMatchStats stats) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildStatItem(context, 'Goals', stats.goals.toString(), Colors.green),
        _buildStatItem(
          context,
          'Assists',
          stats.assists.toString(),
          Colors.blue,
        ),
        _buildStatItem(context, 'Minutes', '${stats.minutes}\'', Colors.orange),
        if (stats.cleanSheet) _buildStatItem(context, 'CS', '✓', Colors.purple),
        if (stats.yellowCards > 0)
          _buildStatItem(
            context,
            'YC',
            stats.yellowCards.toString(),
            Colors.yellow.shade700,
          ),
        if (stats.redCards > 0)
          _buildStatItem(context, 'RC', stats.redCards.toString(), Colors.red),
      ],
    );
  }

  Widget _buildStatItem(
    BuildContext context,
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 14,
              tablet: 15,
              desktop: 16,
            ),
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 10,
              tablet: 11,
              desktop: 12,
            ),
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildBreakdownSection(
    BuildContext context,
    ScoringResult result,
    ScoringController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Points Breakdown',
          style: GoogleFonts.poppins(
            fontSize: Responsive.responsiveFontSize(
              context,
              mobile: 12,
              tablet: 13,
              desktop: 14,
            ),
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        SizedBox(
          height: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
        ),
        Wrap(
          spacing: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
          runSpacing: Responsive.isMobile(context)
              ? 4.0
              : Responsive.isTablet(context)
              ? 6.0
              : 8.0,
          children: result.breakdown.entries
              .where((entry) => entry.value != 0)
              .map((entry) => _buildBreakdownChip(entry, controller))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildBreakdownChip(
    MapEntry<String, int> entry,
    ScoringController controller,
  ) {
    final isPositive = entry.value > 0;
    final color = isPositive ? Colors.green : Colors.red;

    return Builder(
      builder: (context) => Container(
        padding: EdgeInsets.symmetric(
          horizontal: Responsive.isMobile(context)
              ? 8.0
              : Responsive.isTablet(context)
              ? 10.0
              : 12.0,
          vertical: Responsive.isMobile(context)
              ? 4.0
              : Responsive.isTablet(context)
              ? 6.0
              : 8.0,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? color.withOpacity(0.2)
              : color.withOpacity(0.1),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? color.withOpacity(0.4)
                : color.withOpacity(0.3),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPositive ? Icons.add : Icons.remove,
              size: Responsive.isMobile(context)
                  ? 12.0
                  : Responsive.isTablet(context)
                  ? 14.0
                  : 16.0,
              color: color,
            ),
            SizedBox(
              width: Responsive.isMobile(context)
                  ? 4.0
                  : Responsive.isTablet(context)
                  ? 6.0
                  : 8.0,
            ),
            Text(
              '${controller.getBreakdownDescription(entry.key)}: ${controller.formatPoints(entry.value)}',
              style: GoogleFonts.poppins(
                fontSize: Responsive.responsiveFontSize(
                  context,
                  mobile: 10,
                  tablet: 11,
                  desktop: 12,
                ),
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build initials for player placeholder
  Widget _buildInitials(BuildContext context) {
    return Center(
      child: Text(
        playerName.isNotEmpty ? playerName.substring(0, 1).toUpperCase() : '?',
        style: GoogleFonts.poppins(
          fontSize: Responsive.responsiveFontSize(
            context,
            mobile: 18,
            tablet: 20,
            desktop: 22,
          ),
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade800,
        ),
      ),
    );
  }

  /// Convert photoUrl to full URL for proper image loading
  String? _getFullPhotoUrl(String? photoUrl) {
    print('[DEBUG] PlayerCard: Input photoUrl: $photoUrl');

    if (photoUrl == null || photoUrl.isEmpty) {
      print('[DEBUG] PlayerCard: photoUrl is null or empty');
      return null;
    }

    if (photoUrl.startsWith('http')) {
      final sanitized = NetworkConfig.sanitizeUrl(photoUrl);
      print('[DEBUG] PlayerCard: Returning sanitized URL: $sanitized');
      return sanitized;
    }

    if (photoUrl.startsWith('images/')) {
      // Try the dedicated image endpoint first
      final parts = photoUrl.split('/');
      print('[DEBUG] PlayerCard: Parts: $parts');

      if (parts.length >= 3) {
        final type = parts[1]; // 'badges' or 'players' (skip 'images')
        final filename = parts[2]; // filename

        // Ensure the URL has proper protocol
        final baseUrl = NetworkConfig.mockImagesApiUrl;
        final fullUrl = '$baseUrl/$type/$filename';

        print('[DEBUG] PlayerCard: Converting $photoUrl to $fullUrl');
        print(
          '[DEBUG] PlayerCard: NetworkConfig.backendUrl: ${NetworkConfig.backendUrl}',
        );
        print(
          '[DEBUG] PlayerCard: NetworkConfig.mockImagesApiUrl: ${NetworkConfig.mockImagesApiUrl}',
        );
        print('[DEBUG] PlayerCard: Final constructed URL: $fullUrl');

        // Validate URL format
        if (!fullUrl.startsWith('http://') && !fullUrl.startsWith('https://')) {
          print(
            '[ERROR] PlayerCard: Invalid URL format - missing protocol: $fullUrl',
          );
          return null;
        }

        return fullUrl;
      }
      // Fallback to static endpoint
      final fallbackUrl = '${NetworkConfig.staticFilesUrl}/$photoUrl';
      print('[DEBUG] PlayerCard: Using fallback URL: $fallbackUrl');

      // Validate fallback URL format
      if (!fallbackUrl.startsWith('http://') &&
          !fallbackUrl.startsWith('https://')) {
        print(
          '[ERROR] PlayerCard: Invalid fallback URL format - missing protocol: $fallbackUrl',
        );
        return null;
      }

      return fallbackUrl;
    }

    if (photoUrl.startsWith('/static/')) {
      final staticUrl = '${NetworkConfig.imageBaseUrl}$photoUrl';
      print('[DEBUG] PlayerCard: Using static URL: $staticUrl');

      // Validate static URL format
      if (!staticUrl.startsWith('http://') &&
          !staticUrl.startsWith('https://')) {
        print(
          '[ERROR] PlayerCard: Invalid static URL format - missing protocol: $staticUrl',
        );
        return null;
      }

      return staticUrl;
    }

    print('[DEBUG] PlayerCard: Using original URL: $photoUrl');
    return photoUrl;
  }
}

class PlayerCardSkeleton extends StatelessWidget {
  const PlayerCardSkeleton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            // Skeleton avatar
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.shade700
                    : Colors.grey.shade300,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),

            // Skeleton text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 16,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade700
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 12,
                    width: 100,
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.grey.shade700
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),

            // Skeleton points
            Container(
              height: 32,
              width: 60,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.shade700
                    : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
