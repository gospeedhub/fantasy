import 'package:get/get.dart';
import '../models/league_model.dart';
import '../models/league_member_model.dart';
import '../models/user_team_model.dart';
import '../services/league_service.dart';
import 'team_controller.dart';

class LeagueController extends GetxController {
  final LeagueService _leagueService = LeagueService();
  
  final RxList<League> userLeagues = <League>[].obs;
  final Rx<League?> currentLeague = Rx<League?>(null);
  final Rx<UserTeam?> currentTeam = Rx<UserTeam?>(null);
  final RxBool isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadUserLeagues();
  }

  // Load user's leagues
  Future<void> loadUserLeagues() async {
    try {
      isLoading.value = true;
      final leagues = await _leagueService.getUserLeagues();
      userLeagues.assignAll(leagues);
    } catch (e) {
      Get.snackbar('Error', 'Failed to load leagues: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Create new league
  Future<void> createLeague({
    required String name,
    required String description,
    required bool isPublic,
    int maxParticipants = 20,
  }) async {
    try {
      isLoading.value = true;
      final league = await _leagueService.createLeague(
        name: name,
        description: description,
        isPublic: isPublic,
        maxParticipants: maxParticipants,
      );
      
      userLeagues.add(league);
      currentLeague.value = league;
      
      Get.snackbar('Success', 'League created successfully!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to create league: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Join league by invite code
  Future<void> joinLeagueByCode(String inviteCode) async {
    try {
      isLoading.value = true;
      final league = await _leagueService.joinLeagueByCode(inviteCode);
      
      userLeagues.add(league);
      currentLeague.value = league;
      
      Get.snackbar('Success', 'Successfully joined league!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to join league: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Select league
  void selectLeague(League league) {
    currentLeague.value = league;
    loadLeagueTeam(league.id);
  }

  // Load team for current league
  Future<void> loadLeagueTeam(String leagueId) async {
    try {
      final team = await _leagueService.getUserTeam(leagueId);
      currentTeam.value = team;
    } catch (e) {
      print('Failed to load team: $e');
    }
  }

  // Save current team
  Future<void> saveCurrentTeam() async {
    if (currentLeague.value == null) return;
    
    try {
      isLoading.value = true;
      final teamController = Get.find<TeamController>();
      
      final teamData = UserTeam(
        userId: 'current_user_id', // Get from auth service
        leagueId: currentLeague.value!.id,
        teamName: 'My Team', // Allow user to set team name
        formation: teamController.selectedFormation.value ?? teamController.defaultFormation,
        selectedPlayers: teamController.selected.map((p) => p.id).toList(),
        substitutes: teamController.substitutes.map((p) => p.id).toList(),
        captain: null, // TODO: Implement captain selection
        viceCaptain: null, // TODO: Implement vice-captain selection
        totalTeamValue: teamController.usedBudget,
        remainingBudget: teamController.remainingBudget,
        lastUpdatedAt: DateTime.now(),
        isComplete: teamController.isFormationComplete,
      );
      
      final savedTeam = await _leagueService.saveUserTeam(
        currentLeague.value!.id,
        teamData,
      );
      
      currentTeam.value = savedTeam;
      Get.snackbar('Success', 'Team saved successfully!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to save team: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Update league status
  Future<void> updateLeagueStatus(String status) async {
    if (currentLeague.value == null) return;
    
    try {
      isLoading.value = true;
      await _leagueService.updateLeagueStatus(currentLeague.value!.id, status);
      
      // Update local league data
      final updatedLeague = currentLeague.value!.copyWith(status: status);
      currentLeague.value = updatedLeague;
      
      // Update in leagues list
      final index = userLeagues.indexWhere((l) => l.id == updatedLeague.id);
      if (index != -1) {
        userLeagues[index] = updatedLeague;
      }
      
      Get.snackbar('Success', 'League status updated successfully!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to update league status: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Delete current league
  Future<void> deleteCurrentLeague() async {
    if (currentLeague.value == null) return;
    
    try {
      isLoading.value = true;
      await _leagueService.deleteLeague(currentLeague.value!.id);
      
      // Remove from local lists
      userLeagues.removeWhere((l) => l.id == currentLeague.value!.id);
      currentLeague.value = null;
      currentTeam.value = null;
      
      Get.snackbar('Success', 'League deleted successfully!');
    } catch (e) {
      Get.snackbar('Error', 'Failed to delete league: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Get league details
  Future<Map<String, dynamic>?> getLeagueDetails(String leagueId) async {
    try {
      return await _leagueService.getLeagueDetails(leagueId);
    } catch (e) {
      Get.snackbar('Error', 'Failed to get league details: $e');
      return null;
    }
  }

  // Check if user is league owner
  bool isLeagueOwner(League league) {
    return league.createdBy == 'current_user_id'; // Replace with actual user ID
  }

  // Check if user is league admin
  bool isLeagueAdmin(League league) {
    // This would need to be implemented based on your user role system
    return isLeagueOwner(league);
  }

  // Get leagues by status
  List<League> getLeaguesByStatus(String status) {
    return userLeagues.where((league) => league.status == status).toList();
  }

  // Get active leagues
  List<League> get activeLeagues => getLeaguesByStatus('active');

  // Get drafting leagues
  List<League> get draftingLeagues => getLeaguesByStatus('drafting');

  // Get completed leagues
  List<League> get completedLeagues => getLeaguesByStatus('completed');
}
