import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class AppStateController extends GetxController {
  static const String _hasJoinedLeagueKey = 'has_joined_league_v1';
  static const String _leagueNameKey = 'league_name_v1';
  static const String _leagueCodeKey = 'league_code_v1';
  static const String _leagueIsPublicKey = 'league_is_public_v1';

  final GetStorage _box = GetStorage();

  final RxBool hasJoinedLeague = false.obs;
  final RxString leagueName = ''.obs;
  final RxString leagueCode = ''.obs;
  final RxBool leagueIsPublic = true.obs;

  @override
  void onInit() {
    super.onInit();
    hasJoinedLeague.value = _box.read(_hasJoinedLeagueKey) ?? false;
    leagueName.value = _box.read(_leagueNameKey) ?? '';
    leagueCode.value = _box.read(_leagueCodeKey) ?? '';
    leagueIsPublic.value = _box.read(_leagueIsPublicKey) ?? true;

    everAll([hasJoinedLeague, leagueName, leagueCode, leagueIsPublic], (_) {
      _box.write(_hasJoinedLeagueKey, hasJoinedLeague.value);
      _box.write(_leagueNameKey, leagueName.value);
      _box.write(_leagueCodeKey, leagueCode.value);
      _box.write(_leagueIsPublicKey, leagueIsPublic.value);
    });
  }

  void joinExistingLeague({required String code}) {
    leagueCode.value = code.trim();
    leagueName.value = 'Public League';
    leagueIsPublic.value = true;
    hasJoinedLeague.value = true;
  }

  void createLeague({required String name, required String code, required bool isPublic}) {
    leagueName.value = name.trim();
    leagueCode.value = code.trim();
    leagueIsPublic.value = isPublic;
    hasJoinedLeague.value = true;
  }

  /// Clear all app state data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('🧹 AppStateController: Clearing all app state data...');
      
      // Clear all reactive variables
      hasJoinedLeague.value = false;
      leagueName.value = '';
      leagueCode.value = '';
      leagueIsPublic.value = true;
      
      // Clear local storage
      _box.remove(_hasJoinedLeagueKey);
      _box.remove(_leagueNameKey);
      _box.remove(_leagueCodeKey);
      _box.remove(_leagueIsPublicKey);
      
      print('✅ AppStateController: All app state data cleared');
    } catch (e) {
      print('❌ AppStateController: Error clearing data: $e');
    }
  }
}


