import 'package:get/get.dart';
import 'admin_api_service.dart';

class AdminPredictionService extends GetxService {
  final AdminApiService _apiService = Get.find<AdminApiService>();

  /// Get prediction global settings
  Future<Map<String, dynamic>> getSettings() async {
    return _apiService.get('/api/admin/predictions/settings');
  }

  /// Update prediction global status (scheduled, forced_open, forced_closed)
  Future<Map<String, dynamic>> updateStatus(String status,
      {int? gameweek, String? reason}) async {
    final Map<String, dynamic> body = {'status': status};
    if (gameweek != null) body['gameweek'] = gameweek;
    if (reason != null) body['reason'] = reason;
    return _apiService.post('/api/admin/predictions/toggle', body);
  }

  /// Get upcoming matches with admin flags
  Future<Map<String, dynamic>> getMatches() async {
    return _apiService.get(
      '/api/predictions/upcoming-matches?admin=true&filterWithin24Hours=false',
    );
  }

  /// Toggle match visibility for predictions
  Future<Map<String, dynamic>> toggleMatchVisibility(
    String matchId,
    bool isHidden,
  ) async {
    return _apiService.post('/api/admin/predictions/matches/toggle', {
      'matchId': matchId,
      'isHidden': isHidden,
    });
  }



  /// Send notifications to users that predictions are open
  Future<Map<String, dynamic>> sendNotifications() async {
    return _apiService.post('/api/admin/predictions/notify', {});
  }


}
