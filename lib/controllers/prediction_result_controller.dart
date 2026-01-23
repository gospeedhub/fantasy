import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/prediction_result_model.dart';
import '../services/prediction_result_service.dart';

class PredictionResultController extends GetxController {
  final PredictionResultService _service = PredictionResultService();
  
  // Observable state
  final Rx<PredictionResultState> _state = Rx<PredictionResultState>(
    const PredictionResultState()
  );

  // Getters
  PredictionResultState get state => _state.value;
  List<PredictionResult> get allPredictions => _state.value.allPredictions;
  List<PredictionResult> get seasonPredictions => _state.value.seasonPredictions;
  List<PredictionResult> get weeklyPredictions => _state.value.weeklyPredictions;
  bool get isLoading => _state.value.isLoading;
  String get errorMessage => _state.value.errorMessage;
  PredictionResultFilter get filter => _state.value.filter;

  @override
  void onInit() {
    super.onInit();
    loadPredictionResults();
  }

  /// Load prediction results from service
  Future<void> loadPredictionResults() async {
    _updateState(_state.value.copyWith(isLoading: true, errorMessage: ''));
    
    try {
      final newState = await _service.loadPredictionResults();
      _updateState(newState);
    } catch (e) {
      _updateState(_state.value.copyWith(
        isLoading: false,
        errorMessage: 'Failed to load prediction results: $e',
      ));
    }
  }

  /// Refresh prediction results
  Future<void> refreshPredictionResults() async {
    await loadPredictionResults();
  }

  /// Update search query filter
  void updateSearchQuery(String query) {
    final newFilter = filter.copyWith(searchQuery: query);
    _updateState(_state.value.copyWith(filter: newFilter));
  }

  /// Update status filter
  void updateStatusFilter(String status) {
    final newFilter = filter.copyWith(statusFilter: status);
    _updateState(_state.value.copyWith(filter: newFilter));
  }

  /// Update type filter
  void updateTypeFilter(String type) {
    final newFilter = filter.copyWith(typeFilter: type);
    _updateState(_state.value.copyWith(filter: newFilter));
  }

  /// Clear all filters
  void clearFilters() {
    final newFilter = const PredictionResultFilter();
    _updateState(_state.value.copyWith(filter: newFilter));
  }

  /// Get filtered predictions for a specific tab
  List<PredictionResult> getFilteredPredictions(int tabIndex) {
    return _state.value.getFilteredPredictions(tabIndex);
  }

  /// Get prediction statistics
  Map<String, int> getPredictionStats(int tabIndex) {
    final predictions = getFilteredPredictions(tabIndex);
    return _service.getPredictionStats(predictions);
  }

  /// Format date for display
  String formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    // Debug logging to check what date we're receiving
    print('[DEBUG] PredictionResultController.formatDate: Received date: $date');
    print('[DEBUG] PredictionResultController.formatDate: Current time: $now');
    print('[DEBUG] PredictionResultController.formatDate: Difference: $difference');
    
    if (difference.inDays == 0) {
      final result = 'Today ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      print('[DEBUG] PredictionResultController.formatDate: Result: $result');
      return result;
    } else if (difference.inDays == 1) {
      final result = 'Yesterday ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      print('[DEBUG] PredictionResultController.formatDate: Result: $result');
      return result;
    } else if (difference.inDays < 7) {
      final result = '${difference.inDays} days ago';
      print('[DEBUG] PredictionResultController.formatDate: Result: $result');
      return result;
    } else {
      final result = '${date.day}/${date.month}/${date.year}';
      print('[DEBUG] PredictionResultController.formatDate: Result: $result');
      return result;
    }
  }

  /// Get status color for UI
  Color getStatusColor(String status) {
    switch (status) {
      case 'correct':
        return Colors.green;
      case 'incorrect':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  /// Get status icon for UI
  IconData getStatusIcon(String status) {
    switch (status) {
      case 'correct':
        return Icons.check_circle;
      case 'incorrect':
        return Icons.cancel;
      default:
        return Icons.schedule;
    }
  }

  /// Get status text for UI
  String getStatusText(String status) {
    switch (status) {
      case 'correct':
        return 'Correct';
      case 'incorrect':
        return 'Incorrect';
      default:
        return 'Pending';
    }
  }

  /// Get icon data for prediction type
  IconData getPredictionIcon(String iconName) {
    switch (iconName) {
      case 'emoji_events':
        return Icons.emoji_events;
      case 'sports_soccer':
        return Icons.sports_soccer;
      default:
        return Icons.help_outline;
    }
  }

  /// Get color for prediction type
  Color getPredictionColor(String colorName) {
    switch (colorName) {
      case 'blue':
        return Colors.blue;
      case 'orange':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  /// Update state and notify listeners
  void _updateState(PredictionResultState newState) {
    _state.value = newState;
  }
}

