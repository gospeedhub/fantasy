import 'package:get/get.dart';
import '../../models/football/knockout_match_model.dart';
import '../../models/football/knockout_team_model.dart';
import '../../services/admin/knockout_admin_service.dart';

class KnockoutManagerController extends GetxController {
  final KnockoutAdminService _service = Get.find<KnockoutAdminService>();
  
  var teams = <KnockoutTeam>[].obs;
  var matches = <KnockoutMatch>[].obs;
  var isLoading = true.obs;

  @override
  void onInit() {
    super.onInit();
    // Bind matches and teams to real-time streams
    matches.bindStream(_service.getMatchesStream());
    teams.bindStream(_service.getTeamsStream());
    refreshData(silent: true);
  }

  Future<void> refreshData({bool silent = false}) async {
    if (!silent) isLoading.value = true;
    try {
      await _service.initializeBracket();
      // Belt and suspenders: Manual fetch as fallback for the streams
      teams.value = await _service.getTeams();
      matches.value = await _service.getMatches();
    } catch (e) {
      print('Error refreshing knockout data: $e');
    } finally {
      isLoading.value = false; // Always set to false when done
    }
  }

  /// Get teams that are NOT already in use in the specified round
  List<KnockoutTeam> getAvailableTeams(BracketRound round, String? currentTeamId) {
    final teamsInRound = matches
        .where((m) => m.round == round)
        .expand((m) => [m.team1?.id, m.team2?.id])
        .where((id) => id != null && id != currentTeamId)
        .toSet();

    return teams.where((t) => !teamsInRound.contains(t.id)).toList();
  }

  Future<void> addTeam(String name, String code, String flagUrl) async {
    final team = KnockoutTeam(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name,
      code: code.toUpperCase(),
      flagUrl: flagUrl,
    );
    await _service.addTeam(team);
    refreshData(silent: true);
  }

  Future<void> updateTeam(KnockoutTeam team) async {
    await _service.updateTeam(team);
    refreshData(silent: true);
  }

  Future<void> updateMatch(KnockoutMatch match) async {
    await _service.updateMatch(match);
    refreshData(silent: true);
  }

  Future<void> clearWinner(KnockoutMatch match) async {
    final updatedMatch = match.copyWith(clearWinner: true);
    await updateMatch(updatedMatch);
  }

  Future<void> deleteTeam(String teamId) async {
    await _service.deleteTeam(teamId);
    refreshData(silent: true);
  }
}
