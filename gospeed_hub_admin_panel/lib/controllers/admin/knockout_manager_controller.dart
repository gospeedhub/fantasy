import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:gospeed_hub_admin_panel/services/toast_service.dart';
import 'package:gospeed_hub_admin_panel/utils/fifa_teams_data.dart';
import '../../models/football/knockout_match_model.dart';
import '../../models/football/knockout_team_model.dart';
import '../../services/admin/knockout_admin_service.dart';

class KnockoutManagerController extends GetxController {
  final KnockoutAdminService _service = Get.find<KnockoutAdminService>();

  var teams = <KnockoutTeam>[].obs;
  var matches = <KnockoutMatch>[].obs;
  var isLoading = true.obs;
  
  // Explicit scroll controller to handle off-screen navigation
  final ScrollController scrollController = ScrollController();

  // Track expanded rounds and match keys for intelligent navigation
  var expandedRounds = <BracketRound, bool>{}.obs;
  final roundKeys = <BracketRound, GlobalKey>{};
  final matchKeys = <String, GlobalKey>{};
  final expansionControllers = <BracketRound, ExpansionTileController>{};
  final Rx<String?> highlightedMatchId = Rx<String?>(null);

  GlobalKey getRoundKey(BracketRound round) =>
      roundKeys.putIfAbsent(round, () => GlobalKey());

  GlobalKey getMatchKey(String matchId) =>
      matchKeys.putIfAbsent(matchId, () => GlobalKey());

  ExpansionTileController getExpansionController(BracketRound round) =>
      expansionControllers.putIfAbsent(round, () => ExpansionTileController());

  void setRoundExpanded(BracketRound round, bool expanded) {
    expandedRounds[round] = expanded;
  }

  /// Navigate to a source match: expand its round, scroll to it, flash it
  void navigateToMatch(String matchId, BracketRound round) async {
    // 1. First ensure the round section itself is visible in the ListView
    // If context is null, it means the round card is scrolled off-screen (lazy loading)
    final roundCtx = getRoundKey(round).currentContext;
    
    if (roundCtx == null) {
      // Fallback: If it's R32 (most common target from R16) and off-screen, scroll to top
      if (round == BracketRound.r32) {
        await scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
        );
      } else {
        // For other rounds, find approximately where they are
        final rounds = [
          BracketRound.r32,
          BracketRound.r16,
          BracketRound.qf,
          BracketRound.sf,
          BracketRound.finalMatch,
        ];
        final roundIndex = rounds.indexOf(round);
        
        if (roundIndex != -1) {
          await scrollController.animateTo(
            roundIndex * 150.0, // Conservative estimate
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
    } else {
      await Scrollable.ensureVisible(
        roundCtx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.1,
      );
    }

    // 2. Expand the round
    expandedRounds[round] = true;
    try {
      final ctrl = expansionControllers[round];
      if (ctrl != null) {
        ctrl.expand();
      }
    } catch (_) {}

    // 3. Retry finding the match context once expanded
    _scrollToMatch(matchId, 0);
  }

  void _scrollToMatch(String matchId, int attempt) {
    if (attempt > 15) return; // Increased retry count for slower devices

    Future.delayed(Duration(milliseconds: attempt == 0 ? 100 : 200), () {
      final ctx = getMatchKey(matchId).currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 500),
          alignment: 0.5,
        );
        highlightedMatchId.value = matchId;
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (highlightedMatchId.value == matchId) {
            highlightedMatchId.value = null;
          }
        });
      } else {
        _scrollToMatch(matchId, attempt + 1);
      }
    });
  }

  @override
  void onInit() {
    super.onInit();
    
    // Bind matches and teams to real-time streams
    // We remove refreshData() to avoid redundant network calls on startup
    matches.bindStream(_service.getMatchesStream());
    teams.bindStream(_service.getTeamsStream());
    
    // Once both streams have emitted at least once, we stop the loading indicator.
    // This ensures that "No Teams" is only shown if the database is truly empty.
    var matchesArrived = false;
    var teamsArrived = false;

    void checkLoading() {
      if (matchesArrived && teamsArrived) {
        isLoading.value = false;
      }
    }

    once(matches, (_) {
      matchesArrived = true;
      checkLoading();
    });

    once(teams, (_) {
      teamsArrived = true;
      checkLoading();
    });
  }

  Future<void> refreshData({bool silent = false}) async {
    if (!silent) isLoading.value = true;
    try {
      // Removed automatic call to initializeBracket to prevent unintended wipes
      // initializeBracket() should now be a manual action via a button

      // Fetch data
      teams.value = await _service.getTeams();
      matches.value = await _service.getMatches();
    } catch (e) {
      print('Error refreshing knockout data: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Manually initialize the tournament bracket
  Future<void> manualInitialize() async {
    isLoading.value = true;
    try {
      await _service.initializeBracket();
      await refreshData(silent: true);
      ToastService.showSuccess('Tournament initialized successfully');
    } catch (e) {
      ToastService.showError('Failed to initialize tournament: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> seedTeams() async {
    isLoading.value = true;
    try {
      await _service.seedTeams();
      await refreshData(silent: true);
      ToastService.showSuccess('48 FIFA teams seeded successfully');
    } catch (e) {
      ToastService.showError('Failed to seed teams: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// Find the source match for a given slot
  KnockoutMatch? findSourceMatch(String matchId, bool isSlot1) {
    final normalizedTargetId = matchId
        .replaceAll('_m', '_')
        .replaceAll('match_', '')
        .trim()
        .toLowerCase();

    return matches.firstWhereOrNull((m) {
      if (m.nextMatchId == null || m.nextMatchId!.isEmpty) return false;
      
      final normalizedNextId = m.nextMatchId!
          .replaceAll('_m', '_')
          .replaceAll('match_', '')
          .trim()
          .toLowerCase();

      return (normalizedNextId == normalizedTargetId || m.nextMatchId == matchId) &&
          m.isTeam1InNextMatch == isSlot1;
    });
  }

  /// Get teams available for a specific match slot
  List<KnockoutTeam> getAvailableTeams(KnockoutMatch match, bool isSlot1) {
    if (match.round == BracketRound.r32) {
      // For Round of 32, show all 48 predefined teams that aren't already assigned in this round
      final currentId = isSlot1 ? match.team1?.id : match.team2?.id;
      final teamsInRound = matches
          .where((m) => m.round == BracketRound.r32)
          .expand((m) => [m.team1?.id, m.team2?.id])
          .where((id) => id != null && id != currentId)
          .toSet();

      return teams.where((t) => !teamsInRound.contains(t.id)).toList();
    } else {
      // For later rounds, only show teams from the preceding match that feeds this slot
      final sourceMatch = findSourceMatch(match.id, isSlot1);

      if (sourceMatch == null) return [];

      // Only show teams if the previous match has participants
      List<KnockoutTeam> available = [];
      if (sourceMatch.team1 != null) available.add(sourceMatch.team1!);
      if (sourceMatch.team2 != null) available.add(sourceMatch.team2!);
      return available;
    }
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

  Future<void> updateMatch(
    KnockoutMatch match, {
    KnockoutTeam? manualAssignTeam,
    bool? isSlot1,
  }) async {
    // Optimistic UI Update: Update local list immediately for instant feedback
    final index = matches.indexWhere((m) => m.id == match.id);
    if (index != -1) {
      matches[index] = match;
      matches.refresh();
    }

    // Upward Propagation Logic:
    // If an admin manually assigns a team in a later round,
    // automatically set that team as the winner in the previous round match.
    if (match.round != BracketRound.r32 &&
        manualAssignTeam != null &&
        isSlot1 != null) {
      final sourceMatch = findSourceMatch(match.id, isSlot1);

      if (sourceMatch != null && sourceMatch.winnerId != manualAssignTeam.id) {
        final updatedSource = sourceMatch.copyWith(winnerId: manualAssignTeam.id);
        
        // Optimistically update source match too
        final sIndex = matches.indexWhere((m) => m.id == updatedSource.id);
        if (sIndex != -1) {
          matches[sIndex] = updatedSource;
          matches.refresh();
        }

        await _service.updateMatch(updatedSource);
        return;
      }
    }

    await _service.updateMatch(match);
  }

  Future<void> clearWinner(KnockoutMatch match) async {
    final updatedMatch = match.copyWith(clearWinner: true);
    await updateMatch(updatedMatch);
  }

  Future<void> deleteTeam(String teamId) async {
    await _service.deleteTeam(teamId);
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }
}
