import 'package:get/get.dart';

/// Service for managing date range filters
/// Separates date range logic from UI components
class DateRangeFilterService extends GetxService {
  /// Available preset ranges
  static const Map<String, String> presetRanges = {
    'hourly': 'Last 24 Hours',
    'daily': 'Today',
    'weekly': 'Last 7 Days',
    'monthly': 'Last 30 Days',
    'custom': 'Custom Range',
  };

  /// Get all available preset range keys
  static List<String> get presetRangeKeys => presetRanges.keys.toList();

  /// Get display name for a range key
  static String getRangeDisplayName(String rangeKey) {
    return presetRanges[rangeKey] ?? rangeKey;
  }

  /// Calculate start and end dates for a given range
  /// Returns DateTime objects for startDate and endDate
  static Map<String, DateTime> calculateDateRange({
    required String range,
    DateTime? customStartDate,
    DateTime? customEndDate,
  }) {
    final now = DateTime.now();
    // Default to 'now' if no custom end provided
    final baseEndDate = customEndDate ?? now;

    DateTime startDate;
    DateTime endDate;

    switch (range) {
      case 'hourly':
        // Keep precise time. Do NOT snap to 00:00/23:59.
        // Returns exactly the last 24 hours (e.g., 2:30 PM to 2:30 PM)
        endDate = baseEndDate;
        startDate = endDate.subtract(const Duration(hours: 24));
        return {'startDate': startDate, 'endDate': endDate};

      case 'daily':
        // 'Daily' means Today (Since midnight to end of day/current time)
        endDate = baseEndDate;
        startDate = _startOfDay(baseEndDate);
        break;

      case 'weekly':
        // Last 7 days (inclusive of today). Subtract 6 days for 7-day window.
        endDate = _endOfDay(baseEndDate);
        startDate = _startOfDay(baseEndDate.subtract(const Duration(days: 6)));
        break;

      case 'monthly':
        // Last 30 days. Subtract 29 days for 30-day window.
        endDate = _endOfDay(baseEndDate);
        startDate = _startOfDay(baseEndDate.subtract(const Duration(days: 29)));
        break;

      case 'custom':
        if (customStartDate != null && customEndDate != null) {
          // Respect custom inputs, but enforce day boundaries
          startDate = _startOfDay(customStartDate);
          endDate = _endOfDay(customEndDate);
        } else {
          // Fallback: Last 7 days
          endDate = _endOfDay(baseEndDate);
          startDate = _startOfDay(
            baseEndDate.subtract(const Duration(days: 6)),
          );
        }
        break;

      default:
        // Default: Last 7 days
        endDate = _endOfDay(baseEndDate);
        startDate = _startOfDay(baseEndDate.subtract(const Duration(days: 6)));
    }

    return {'startDate': startDate, 'endDate': endDate};
  }

  /// Helper to get 00:00:00 of a date
  static DateTime _startOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  /// Helper to get 23:59:59 of a date
  static DateTime _endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59);
  }

  /// Format date range for API query parameters
  /// Returns ISO 8601 formatted strings
  static Map<String, String> formatDateRangeForApi({
    required String range,
    DateTime? customStartDate,
    DateTime? customEndDate,
  }) {
    final dates = calculateDateRange(
      range: range,
      customStartDate: customStartDate,
      customEndDate: customEndDate,
    );

    return {
      'startDate': dates['startDate']!.toIso8601String(),
      'endDate': dates['endDate']!.toIso8601String(),
    };
  }

  /// Validate custom date range
  /// Returns error message if invalid, null if valid
  static String? validateCustomRange({
    required DateTime? startDate,
    required DateTime? endDate,
  }) {
    if (startDate == null || endDate == null) {
      return 'Please select both start and end dates';
    }

    if (startDate.isAfter(endDate)) {
      return 'Start date must be before end date';
    }

    // Compare dates only, ignoring time components for "Future" check
    // This allows selecting "Today" even if 'now' is a few seconds ahead
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final endDateStart = DateTime(endDate.year, endDate.month, endDate.day);

    if (endDateStart.isAfter(todayStart)) {
      return 'End date cannot be in the future';
    }

    final daysDifference = endDate.difference(startDate).inDays;
    if (daysDifference > 365) {
      return 'Date range cannot exceed 365 days';
    }

    return null; // Valid
  }
}
