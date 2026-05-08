import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:gospeed_hub_admin_panel/utils/fifa_teams_data.dart';
import '../../models/football/knockout_match_model.dart';
import '../../models/football/knockout_team_model.dart';

class KnockoutAdminService extends GetxService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _matchesColl => _firestore
      .collection('knockout_stages')
      .doc('fifa_2026')
      .collection('matches');

  CollectionReference get _teamsColl => _firestore
      .collection('knockout_stages')
      .doc('fifa_2026')
      .collection('teams');

  /// Fetch all teams for seeding
  Future<List<KnockoutTeam>> getTeams() async {
    final snapshot = await _teamsColl.get();
    return snapshot.docs
        .map((doc) => KnockoutTeam.fromJson(doc.data() as Map<String, dynamic>))
        .toList();
  }

  /// Stream of all teams for real-time updates
  Stream<List<KnockoutTeam>> getTeamsStream() {
    return _teamsColl.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => KnockoutTeam.fromJson(doc.data() as Map<String, dynamic>))
          .toList();
    });
  }

  /// Add or update a team and propagate changes to matches
  Future<void> updateTeam(KnockoutTeam team) async {
    // 1. Update the team document
    await _teamsColl.doc(team.id).set(team.toJson());

    // 2. Scan and update all matches that use this team
    final matches = await getMatches();
    for (var match in matches) {
      bool needsUpdate = false;
      KnockoutMatch updatedMatch = match;

      if (match.team1?.id == team.id) {
        updatedMatch = updatedMatch.copyWith(team1: team);
        needsUpdate = true;
      }
      if (match.team2?.id == team.id) {
        updatedMatch = updatedMatch.copyWith(team2: team);
        needsUpdate = true;
      }

      if (needsUpdate) {
        // We use set directly here to avoid triggering propagation logic (only data change)
        await _matchesColl.doc(updatedMatch.id).set(updatedMatch.toJson());
      }
    }
  }

  /// Add a new team
  Future<void> addTeam(KnockoutTeam team) async {
    await _teamsColl.doc(team.id).set(team.toJson());
  }

  /// Delete a team and remove them from all match slots they occupy
  Future<void> deleteTeam(String teamId) async {
    // 1. Delete the team document
    await _teamsColl.doc(teamId).delete();
    
    // 2. Fetch all matches and clear this team from any slot
    final matches = await getMatches();
    for (var match in matches) {
      bool needsUpdate = false;
      KnockoutMatch updatedMatch = match;
      
      if (match.team1?.id == teamId) {
        updatedMatch = updatedMatch.copyWith(clearTeam1: true);
        needsUpdate = true;
      }
      if (match.team2?.id == teamId) {
        updatedMatch = updatedMatch.copyWith(clearTeam2: true);
        needsUpdate = true;
      }
      
      // If we cleared a team, updateMatch will handle winner clearing and propagation
      if (needsUpdate) {
        await updateMatch(updatedMatch);
      }
    }
  }

  /// Fetch all matches
  Future<List<KnockoutMatch>> getMatches() async {
    final snapshot = await _matchesColl.orderBy('positionIndex').get();
    return snapshot.docs
        .map((doc) => KnockoutMatch.fromJson(doc.data() as Map<String, dynamic>))
        .toList();
  }

  /// Stream of all matches for real-time updates
  Stream<List<KnockoutMatch>> getMatchesStream() {
    return _matchesColl.orderBy('positionIndex').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => KnockoutMatch.fromJson(doc.data() as Map<String, dynamic>))
          .toList();
    });
  }

  /// Initialize the bracket slots and seed teams if they don't exist
  Future<void> initializeBracket() async {
    // Always seed teams if they don't exist
    await seedTeams();
    
    // Safety check: Don't initialize if ANY match data exists
    final snapshot = await _matchesColl.limit(1).get();
    if (snapshot.docs.isNotEmpty) {
      print('DEBUG: Bracket already initialized, skipping generation.');
      return;
    }

    final matches = _generateFullBracket();
    final batch = _firestore.batch();
    
    for (var match in matches) {
      batch.set(_matchesColl.doc(match.id), match.toJson());
    }
    
    await batch.commit();
  }

  /// Seed the 48 qualified teams into the database
  Future<void> seedTeams() async {
    final existingTeams = await _teamsColl.limit(1).get();
    if (existingTeams.docs.isNotEmpty) return;

    final batch = _firestore.batch();
    for (var teamData in FifaTeamData.allTeams) {
      final id = teamData.name.toLowerCase().replaceAll(' ', '_');
      final team = KnockoutTeam(
        id: id,
        name: teamData.name,
        code: teamData.code,
        flagUrl: teamData.flagUrl,
      );
      batch.set(_teamsColl.doc(id), team.toJson());
    }
    await batch.commit();
  }

  /// Update a match (e.g. set teams or winner)
  Future<void> updateMatch(KnockoutMatch match) async {
    KnockoutMatch updatedMatch = match;
    
    // 1. Validate winnerId against current teams
    if (updatedMatch.winnerId != null) {
      bool winnerStillExists = (updatedMatch.winnerId == updatedMatch.team1?.id) || 
                              (updatedMatch.winnerId == updatedMatch.team2?.id);
      if (!winnerStillExists) {
        updatedMatch = updatedMatch.copyWith(clearWinner: true);
      }
    }

    // 2. Save the match
    await _matchesColl.doc(updatedMatch.id).set(updatedMatch.toJson());
    
    // 3. Propagate to the next match (always propagate, even if winner is now null)
    if (updatedMatch.nextMatchId != null) {
      await _propagateToNextMatch(updatedMatch);
    }
  }

  Future<void> _propagateToNextMatch(KnockoutMatch currentMatch) async {
    final nextMatchDoc = await _matchesColl.doc(currentMatch.nextMatchId).get();
    if (!nextMatchDoc.exists) return;

    final nextMatch = KnockoutMatch.fromJson(nextMatchDoc.data() as Map<String, dynamic>);
    
    // Determine the team to propagate (null if no winner)
    KnockoutTeam? winner;
    if (currentMatch.winnerId != null) {
      winner = currentMatch.winnerId == currentMatch.team1?.id 
          ? currentMatch.team1 
          : currentMatch.team2;
    }

    KnockoutMatch updatedNextMatch;
    if (currentMatch.isTeam1InNextMatch) {
      updatedNextMatch = nextMatch.copyWith(
        team1: winner,
        clearTeam1: winner == null,
      );
    } else {
      updatedNextMatch = nextMatch.copyWith(
        team2: winner,
        clearTeam2: winner == null,
      );
    }

    // Recursively update if there's a change to ensure full propagation
    if (updatedNextMatch.toJson().toString() != nextMatch.toJson().toString()) {
      await updateMatch(updatedNextMatch);
    }
  }

  List<KnockoutMatch> _generateFullBracket() {
    List<KnockoutMatch> matches = [];
    
    // Round of 32 (16 matches: 1-16)
    for (int i = 1; i <= 16; i++) {
      matches.add(KnockoutMatch(
        id: 'r32_m$i',
        round: BracketRound.r32,
        positionIndex: i,
        nextMatchId: 'r16_m${(i + 1) ~/ 2}',
        isTeam1InNextMatch: i % 2 != 0,
      ));
    }
    
    // Round of 16 (8 matches: 17-24)
    for (int i = 1; i <= 8; i++) {
      matches.add(KnockoutMatch(
        id: 'r16_m$i',
        round: BracketRound.r16,
        positionIndex: i + 16,
        nextMatchId: 'qf_m${(i + 1) ~/ 2}',
        isTeam1InNextMatch: i % 2 != 0,
      ));
    }
    
    // Quarter-finals (4 matches: 25-28)
    for (int i = 1; i <= 4; i++) {
      matches.add(KnockoutMatch(
        id: 'qf_m$i',
        round: BracketRound.qf,
        positionIndex: i + 24,
        nextMatchId: 'sf_m${(i + 1) ~/ 2}',
        isTeam1InNextMatch: i % 2 != 0,
      ));
    }
    
    // Semi-finals (2 matches: 29-30)
    for (int i = 1; i <= 2; i++) {
      matches.add(KnockoutMatch(
        id: 'sf_m$i',
        round: BracketRound.sf,
        positionIndex: i + 28,
        nextMatchId: 'final_m1',
        isTeam1InNextMatch: i % 2 != 0,
      ));
    }
    
    // Final (1 match: 31)
    matches.add(KnockoutMatch(
      id: 'final_m1',
      round: BracketRound.finalMatch,
      positionIndex: 31,
    ));
    
    return matches;
  }
}
