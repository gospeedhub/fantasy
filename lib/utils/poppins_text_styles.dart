import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Helper class for consistent Poppins text styles throughout the app
class PoppinsTextStyles {
  // Private constructor to prevent instantiation
  PoppinsTextStyles._();

  /// Large title style for main headings
  static TextStyle titleLarge(BuildContext context) => GoogleFonts.poppins(
    fontSize: 22,
    fontWeight: FontWeight.bold,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Medium title style for section headers
  static TextStyle titleMedium(BuildContext context) => GoogleFonts.poppins(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Small title style for card headers
  static TextStyle titleSmall(BuildContext context) => GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Body large style for main content
  static TextStyle bodyLarge(BuildContext context) => GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Body medium style for regular text
  static TextStyle bodyMedium(BuildContext context) => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Body small style for secondary text
  static TextStyle bodySmall(BuildContext context) => GoogleFonts.poppins(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// Label large style for buttons and labels
  static TextStyle labelLarge(BuildContext context) => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Label medium style for smaller labels
  static TextStyle labelMedium(BuildContext context) => GoogleFonts.poppins(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// Label small style for tiny labels
  static TextStyle labelSmall(BuildContext context) => GoogleFonts.poppins(
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// Custom style for welcome text
  static TextStyle welcome(BuildContext context) => GoogleFonts.poppins(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: Colors.white,
  );

  /// Custom style for user name
  static TextStyle userName(BuildContext context) => GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );

  /// Custom style for game week title
  static TextStyle gameWeek(BuildContext context) => GoogleFonts.poppins(
    fontSize: 16,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );

  /// Custom style for points label
  static TextStyle pointsLabel(BuildContext context) => GoogleFonts.poppins(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Colors.white70,
  );

  /// Custom style for points value
  static TextStyle pointsValue(BuildContext context, {bool isLarge = false}) =>
      GoogleFonts.poppins(
        fontSize: isLarge ? 24 : 16,
        fontWeight: FontWeight.bold,
        color: Colors.white,
      );

  /// Custom style for action button text
  static TextStyle actionButton(BuildContext context) => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: Theme.of(context).colorScheme.primary,
  );

  /// Custom style for card title
  static TextStyle cardTitle(BuildContext context, {Color? color}) =>
      GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: color ?? Theme.of(context).colorScheme.onSurface,
      );

  /// Custom style for card subtitle
  static TextStyle cardSubtitle(BuildContext context) => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );

  /// Custom style for fixture team names
  static TextStyle fixtureTeams(BuildContext context) => GoogleFonts.poppins(
    fontSize: 14,
    fontWeight: FontWeight.bold,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Custom style for fixture details
  static TextStyle fixtureDetails(BuildContext context) => GoogleFonts.poppins(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Theme.of(context).colorScheme.onSurface,
  );

  /// Custom style for locked status
  static TextStyle lockedStatus(BuildContext context) => GoogleFonts.poppins(
    fontSize: 8,
    fontWeight: FontWeight.bold,
    color: Colors.white,
  );
}
