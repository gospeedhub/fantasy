import 'package:get/get.dart';
import '../../services/admin/admin_prediction_service.dart';
import '../../services/toast_service.dart';

class AdminPredictionController extends GetxController {
  final AdminPredictionService _service = Get.find<AdminPredictionService>();

  final RxBool isLoading = false.obs;
  final RxString predictionStatus =
      'scheduled'.obs; // 'scheduled', 'forced_open', 'forced_closed'
  final RxInt currentGameweek = 1.obs;
  final RxBool isUpdatingStatus = false.obs;
  final RxList<dynamic> upcomingMatches = <dynamic>[].obs;

  final RxBool isSendingNotification = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    isLoading.value = true;
    try {
      await Future.wait([fetchSettings(), fetchMatches()]);
    } catch (e) {
      print('Error loading prediction data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchSettings() async {
    try {
      final response = await _service.getSettings();
      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        String rawStatus = data['status'] ?? 'scheduled';
        if (rawStatus == 'auto') rawStatus = 'scheduled';
        if (rawStatus == 'open') rawStatus = 'forced_open';
        if (rawStatus == 'closed') rawStatus = 'forced_closed';

        predictionStatus.value = rawStatus;
        currentGameweek.value = data['currentGameweek'] ?? 1;
      }
    } catch (e) {
      print('Error fetching prediction settings: $e');
    }
  }

  Future<void> fetchMatches() async {
    try {
      final response = await _service.getMatches();
      if (response['success'] == true && response['data'] != null) {
        upcomingMatches.assignAll(response['data']);
      }
    } catch (e) {
      print('Error fetching upcoming matches: $e');
    }
  }

  Future<void> updatePredictionStatus(String status, {String? reason}) async {
    isUpdatingStatus.value = true;
    try {
      final response = await _service.updateStatus(
        status,
        gameweek: currentGameweek.value,
        reason: reason,
      );
      if (response['success'] == true) {
        predictionStatus.value = status;
        String message;
        if (status == 'scheduled') {
          message = 'Prediction mode: auto';
        } else if (status == 'forced_open') {
          message = 'Predictions are opened successfully';
        } else {
          message = 'Predictions closed';
        }
        ToastService.showSuccess(message);
      }
    } catch (e) {
      ToastService.showError('Failed to update status: $e');
    } finally {
      isUpdatingStatus.value = false;
    }
  }

  Future<void> toggleMatchVisibility(String matchId, bool isHidden) async {
    try {
      final response = await _service.toggleMatchVisibility(matchId, isHidden);
      if (response['success'] == true) {
        final index = upcomingMatches.indexWhere(
          (m) => m['fixtureId'].toString() == matchId,
        );
        if (index != -1) {
          final updatedMatch = Map<String, dynamic>.from(
            upcomingMatches[index],
          );
          updatedMatch['isHidden'] = isHidden;
          upcomingMatches[index] = updatedMatch;
        }
        ToastService.showSuccess(
          'Match ${isHidden ? 'hidden' : 'shown'} successfully',
        );
      }
    } catch (e) {
      ToastService.showError('Failed to toggle visibility: $e');
    }
  }

  // DEPRECATED: Match-level scoring is removed in favor of gameweek batch scoring
  // Future<Map<String, dynamic>?> scoreMatch(String matchId) async { ... }

  Future<void> sendNotifications() async {
    isSendingNotification.value = true;
    try {
      final response = await _service.sendNotifications();
      if (response['success'] == true) {
        ToastService.showSuccess(
          'Predictions open notifications sent successful',
        );
      }
    } catch (e) {
      ToastService.showError('Failed to send notifications: $e');
    } finally {
      isSendingNotification.value = false;
    }
  }
}
