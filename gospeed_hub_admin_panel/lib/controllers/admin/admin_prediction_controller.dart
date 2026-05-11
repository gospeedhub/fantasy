import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import '../../services/admin/admin_prediction_service.dart';
import '../../services/toast_service.dart';

class AdminPredictionController extends GetxController {
  final AdminPredictionService _service = Get.find<AdminPredictionService>();

  final RxBool isLoading = false.obs;
  final RxString predictionStatus =
      'auto_24h'.obs; // 'auto_24h', 'scheduled', 'forced_open', 'forced_closed'
  final RxInt currentGameweek = 1.obs;
  final Rxn<DateTime> openingTime = Rxn<DateTime>();
  final Rxn<DateTime> closingTime = Rxn<DateTime>();
  final RxBool isUpdatingStatus = false.obs;
  final RxList<dynamic> upcomingMatches = <dynamic>[].obs;

  final RxBool isSendingNotification = false.obs;

  // Bracket Configuration State
  final RxBool isBracketConfigLoading = false.obs;
  final RxMap<String, dynamic> bracketConfig = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    isLoading.value = true;
    try {
      await Future.wait([fetchSettings(), fetchMatches(), loadBracketConfig()]);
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
        String rawStatus = data['status'] ?? 'auto_24h';

        // Normalize status
        if (rawStatus == 'auto') rawStatus = 'auto_24h';
        if (rawStatus == 'open') rawStatus = 'forced_open';
        if (rawStatus == 'closed') rawStatus = 'forced_closed';

        predictionStatus.value = rawStatus;
        currentGameweek.value = data['currentGameweek'] ?? 1;

        if (data['predictionOpeningTime'] != null) {
          openingTime.value = DateTime.parse(
            data['predictionOpeningTime'],
          ).toLocal();
        } else {
          openingTime.value = null;
        }

        if (data['predictionClosingTime'] != null) {
          closingTime.value = DateTime.parse(
            data['predictionClosingTime'],
          ).toLocal();
        } else {
          closingTime.value = null;
        }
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

  Future<void> updatePredictionStatus(
    String status, {
    String? reason,
    DateTime? openTime,
    DateTime? closeTime,
  }) async {
    isUpdatingStatus.value = true;
    try {
      final response = await _service.updateStatus(
        status,
        gameweek: currentGameweek.value,
        reason: reason,
        openingTime: openTime,
        closingTime: closeTime,
      );
      if (response['success'] == true) {
        predictionStatus.value = status;
        if (openTime != null) openingTime.value = openTime;
        if (closeTime != null) closingTime.value = closeTime;

        String message;
        if (status == 'auto_24h') {
          message = 'Prediction mode: Auto (24h Window)';
        } else if (status == 'scheduled') {
          message = 'Prediction mode: Scheduled Window';
        } else if (status == 'forced_open') {
          message = 'Predictions were opened successfully';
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

  Future<void> updateMatchSettings({
    required String matchId,
    bool? isHidden,
    String? status,
    DateTime? openingTime,
    DateTime? closingTime,
  }) async {
    try {
      final response = await _service.updateMatchPredictionSettings(
        matchId: matchId,
        isHidden: isHidden,
        status: status,
        openingTime: openingTime,
        closingTime: closingTime,
      );
      if (response['success'] == true) {
        final index = upcomingMatches.indexWhere(
          (m) => m['fixtureId'].toString() == matchId,
        );
        if (index != -1) {
          final updatedMatch = Map<String, dynamic>.from(
            upcomingMatches[index],
          );
          if (isHidden != null) updatedMatch['isHidden'] = isHidden;
          if (status != null) updatedMatch['predictionStatus'] = status;
          if (openingTime != null)
            updatedMatch['predictionOpeningTime'] = openingTime
                .toIso8601String();
          if (closingTime != null)
            updatedMatch['predictionClosingTime'] = closingTime
                .toIso8601String();

          upcomingMatches[index] = updatedMatch;
        }
        ToastService.showSuccess('Match settings updated successfully');
      }
    } catch (e) {
      ToastService.showError('Failed to update match settings: $e');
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

  // ============================================================================
  // BRACKET CONFIGURATION (SystemConfig)
  // ============================================================================

  Future<void> loadBracketConfig() async {
    try {
      isBracketConfigLoading.value = true;
      final doc = await FirebaseFirestore.instance.collection('systemConfig').doc('bracket').get();
      if (doc.exists) {
        bracketConfig.value = doc.data() ?? {};
      } else {
        bracketConfig.clear();
      }
    } catch (e) {
      print('[ERROR] Error loading bracket config: $e');
    } finally {
      isBracketConfigLoading.value = false;
    }
  }

  Future<void> saveBracketConfig({
    required bool isOpen,
    required DateTime opensAt,
    required DateTime closesAt,
  }) async {
    try {
      await FirebaseFirestore.instance.collection('systemConfig').doc('bracket').set({
        'isPredictionOpen': isOpen,
        'windowOpensAt': Timestamp.fromDate(opensAt),
        'windowClosesAt': Timestamp.fromDate(closesAt),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      
      ToastService.showSuccess('Bracket configuration saved');
      await loadBracketConfig();
    } catch (e) {
      print('[ERROR] Error saving bracket config: $e');
      ToastService.showError('Failed to save bracket config');
    }
  }

  Future<void> notifyUsersBracketOpen() async {
    try {
      final response = await _service.notifyBracketOpen();
      if (response['success'] == true) {
        ToastService.showSuccess('Bracket open notification sent!');
      } else {
        ToastService.showError(response['error']?.toString() ?? 'Failed to send notification');
      }
    } catch (e) {
      print('[ERROR] notifyUsersBracketOpen: $e');
      ToastService.showError('Failed to send notification');
    }
  }
}
