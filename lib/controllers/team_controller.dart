import 'dart:convert';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../models/player_model.dart';

class TeamController extends GetxController {
  static const String _storageKey = 'fantasy_team_selected_players_v1';
  // Set total budget to $1000
  static const double totalBudgetMillions = 1000.0;

  final RxList<PlayerModel> selected = <PlayerModel>[].obs;
  final GetStorage _box = GetStorage();

  double get usedBudgetMillions => selected.fold(0.0, (sum, p) => sum + p.priceMillions);
  double get remainingBudgetMillions => (totalBudgetMillions - usedBudgetMillions).clamp(0.0, totalBudgetMillions);
  double get usedBudgetPercent => (usedBudgetMillions / totalBudgetMillions).clamp(0.0, 1.0);

  @override
  void onInit() {
    super.onInit();
    _restoreFromStorage();
    // Persist on every change
    ever<List<PlayerModel>>(selected, (_) => _persistToStorage());
  }

  bool isInTeam(String playerId) => selected.any((p) => p.id == playerId);

  void addPlayer(PlayerModel player) {
    if (isInTeam(player.id)) return;
    final prospective = usedBudgetMillions + player.priceMillions;
    if (prospective > totalBudgetMillions) {
      Get.snackbar('Budget limit', 'Adding ${player.name} exceeds your budget.');
      return;
    }
    selected.add(player);
  }

  void removePlayer(String playerId) {
    selected.removeWhere((p) => p.id == playerId);
  }

  void clearTeam() => selected.clear();

  void _persistToStorage() {
    final data = selected.map((p) => p.toJson()).toList();
    _box.write(_storageKey, jsonEncode(data));
  }

  void _restoreFromStorage() {
    final raw = _box.read(_storageKey);
    if (raw is String && raw.isNotEmpty) {
      try {
        final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
        final players = list.map((e) => PlayerModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
        selected.assignAll(players);
      } catch (_) {
        // ignore corrupted cache
      }
    }
  }
}


