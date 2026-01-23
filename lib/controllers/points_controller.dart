import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:flutter/material.dart';
import '../controllers/team_controller.dart'; // Added import for TeamController
import '../models/team_buildbudget_model.dart'; // Import for ScoringSystem

/// Comprehensive points controller for the unified points system
class PointsController extends GetxController {
  static const String _pointsKey = 'fantasy_points_total_v2';
  static const String _budgetKey = 'fantasy_budget_v2';
  static const String _transactionsKey = 'fantasy_transactions_v2';
  
  final GetStorage _box = GetStorage();

  // User's total accumulated points
  final RxInt totalPoints = 0.obs;
  
  // Current available budget for team building
  final RxInt availableBudget = ScoringSystem.leagueBudget.obs;
  
  // Transaction history
  final RxList<PointsTransaction> transactions = <PointsTransaction>[].obs;

  @override
  void onInit() {
    super.onInit();
    
    try {
      // Force clear any old cached data to prevent type mismatches
      _forceClearOldData();
      
      // Ensure transactions list is properly initialized
      if (transactions.runtimeType.toString() != 'RxList<PointsTransaction>') {
        print('[WARNING] Type mismatch detected, resetting transactions list...');
        transactions.clear();
        _box.remove(_transactionsKey);
      }
      
      _restoreFromStorage();
      _restoreBudgetFromStorage();
      _restoreTransactionsFromStorage();
      
      // Persist changes
      ever<int>(totalPoints, (v) => _box.write(_pointsKey, v));
      ever<int>(availableBudget, (v) => _box.write(_budgetKey, v));
      ever<List<PointsTransaction>>(transactions, (_) => _persistTransactionsToStorage());
      
      print('[SUCCESS] PointsController initialized successfully');
    } catch (e) {
      print('[ERROR] PointsController initialization: $e');
      // If initialization fails, try to recover (fire and forget)
      _recoverFromError().catchError((error) {
        print('[ERROR] Recovery failed: $error');
      });
    }
  }

  /// Recovery method if initialization fails
  Future<void> _recoverFromError() async {
    print('[ATTEMPTING] Attempting to recover from initialization error...');
    
    try {
      // Clear everything and start fresh
      await nuclearReset();
      
      // Re-initialize with default values
      totalPoints.value = 0;
      availableBudget.value = ScoringSystem.leagueBudget;
      transactions.clear();
      
      print('[SUCCESS] Recovery completed successfully');
    } catch (e) {
      print('[ERROR] Recovery failed: $e');
    }
  }

  /// Force clear any old cached data to prevent type mismatches
  void _forceClearOldData() {
    try {
      // Clear all possible old storage keys - be very aggressive
      final oldKeys = [
        'fantasy_points_total_v1',
        'fantasy_points_total_v2',
        'fantasy_scores_total_v1',
        'fantasy_budget_v1',
        'fantasy_budget_v2',
        'fantasy_transactions_v1',
        'fantasy_transactions_v2',
        // Add any other possible keys
        'fantasy_team_selected_players_v1',
        'fantasy_team_selected_players_v2',
        'fantasy_team_selected_players_v3',
        'fantasy_team_formation_v1',
        'fantasy_team_formation_v2',
      ];
      
      for (final key in oldKeys) {
        _box.remove(key);
      }
      
      // Also try to clear any keys that might contain the old type
      try {
        final allKeys = _box.getKeys();
        for (final key in allKeys) {
          if (key.toString().contains('points') || 
              key.toString().contains('transactions') ||
              key.toString().contains('budget')) {
            _box.remove(key);
          }
        }
      } catch (e) {
        print('[ERROR] Could not clear all keys: $e');
      }
      
      print('[SUCCESS] Old cached data cleared successfully');
    } catch (e) {
      print('[ERROR] Error clearing old data: $e');
    }
  }

  /// Award points to user (from referrals, achievements, etc.)
  void award(int points, {String reason = 'Award', String? source}) {
    totalPoints.value += points;
    availableBudget.value += points;
    
    // Record transaction
    final transaction = PointsTransaction(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: TransactionType.award,
      points: points,
      reason: reason,
      source: source,
      timestamp: DateTime.now(),
    );
    
    transactions.add(transaction);
    
    // Get.snackbar(
    //   'Points Awarded!',
    //   '+$points points for $reason',
    //   backgroundColor: Colors.green,
    //   colorText: Colors.white,
    //   duration: const Duration(seconds: 3),
    // );
  }

  /// Deduct points from user (penalties, etc.)
  void deduct(int points, {String reason = 'Deduction', String? source}) {
    if (availableBudget.value >= points) {
      availableBudget.value -= points;
      
      // Record transaction
      final transaction = PointsTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: TransactionType.deduction,
        points: -points,
        reason: reason,
        source: source,
        timestamp: DateTime.now(),
      );
      
      transactions.add(transaction);
      
      // Get.snackbar(
      //   'Points Deducted',
      //   '-$points points for $reason',
      //   backgroundColor: Colors.red,
      //   colorText: Colors.white,
      //   duration: const Duration(seconds: 3),
      // );
    } else {
      // Get.snackbar(
      //   'Insufficient Points',
      //   'You don\'t have enough points for this deduction',
      //   backgroundColor: Colors.orange,
      //   colorText: Colors.white,
      //   duration: const Duration(seconds: 3),
      // );
    }
  }

  /// Spend budget on team building
  void spendBudget(int points, {String reason = 'Team Building'}) {
    print('[ATTEMPTING] PointsController: Attempting to spend $points points for $reason');
    print('[CURRENT BUDGET] PointsController: Current available budget: ${availableBudget.value}');
    
    if (availableBudget.value >= points) {
      availableBudget.value -= points;
      
      // Record transaction
      final transaction = PointsTransaction(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: TransactionType.spend,
        points: -points,
        reason: reason,
        source: 'Team Builder',
        timestamp: DateTime.now(),
      );
      
      transactions.add(transaction);
      print('[SUCCESS] PointsController: Successfully spent $points points. New budget: ${availableBudget.value}');
    } else {
      print('[ERROR] PointsController: Insufficient budget. Required: $points, Available: ${availableBudget.value}');
    }
  }

  /// Refund budget from team building
  void refundBudget(int points, {String reason = 'Player Removed'}) {
    print('PointsController: Refunding $points points for $reason');
    print('PointsController: Current available budget: ${availableBudget.value}');
    
    availableBudget.value += points;
    
    // Record transaction
    final transaction = PointsTransaction(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
        type: TransactionType.refund,
        points: points,
        reason: reason,
        source: 'Team Builder',
        timestamp: DateTime.now(),
    );
    
    transactions.add(transaction);
    print('PointsController: Successfully refunded $points points. New budget: ${availableBudget.value}');
  }

  /// Get user's budget status
  UserBudget getUserBudget() {
    return UserBudget(
      totalBudget: availableBudget.value,
      usedBudget: 0, // This will be calculated by team controller
      remainingBudget: availableBudget.value,
    );
  }

  /// Get points summary
  Map<String, dynamic> getPointsSummary() {
    final totalAwarded = transactions
        .where((t) => t.type == TransactionType.award)
        .fold(0, (sum, t) => sum + t.points);
    
    final totalDeducted = transactions
        .where((t) => t.type == TransactionType.deduction)
        .fold(0, (sum, t) => sum + t.points.abs());
    
    final totalSpent = transactions
        .where((t) => t.type == TransactionType.spend)
        .fold(0, (sum, t) => sum + t.points.abs());
    
    final totalRefunded = transactions
        .where((t) => t.type == TransactionType.refund)
        .fold(0, (sum, t) => sum + t.points);
    
    return {
      'totalPoints': totalPoints.value,
      'availableBudget': availableBudget.value,
      'totalAwarded': totalAwarded,
      'totalDeducted': totalDeducted,
      'totalSpent': totalSpent,
      'totalRefunded': totalRefunded,
      'netPoints': totalAwarded - totalDeducted,
    };
  }

  /// Get recent transactions
  List<PointsTransaction> getRecentTransactions({int limit = 10}) {
    final sorted = List<PointsTransaction>.from(transactions);
    sorted.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted.take(limit).toList();
  }


  /// Force clear all old data and start fresh (for migration issues)
  void forceClearAndReset() {
    // Clear all storage keys that might contain old data
    _box.remove('fantasy_points_total_v1');
    _box.remove('fantasy_points_total_v2');
    _box.remove('fantasy_scores_total_v1');
    _box.remove('fantasy_budget_v1');
    _box.remove('fantasy_budget_v2');
    _box.remove('fantasy_transactions_v1');
    _box.remove('fantasy_transactions_v2');
    
    // Reset to default values
    totalPoints.value = 0;
    availableBudget.value = ScoringSystem.leagueBudget;
    transactions.clear();
    
    print('Forced clear and reset completed');
  }

  /// Emergency fix for type mismatch issues
  void emergencyFix() {
    print('Emergency fix: Clearing all data and restarting...');
    forceClearAndReset();
    
    // Force a small delay and then reinitialize
    Future.delayed(const Duration(milliseconds: 100), () {
      _restoreFromStorage();
      _restoreBudgetFromStorage();
      _restoreTransactionsFromStorage();
      print('Emergency fix completed');
    });
  }

  /// Nuclear option - completely reset everything
  Future<void> nuclearReset() async {
    print('Nuclear reset: Completely clearing all data...');
    
    // Clear all storage
    try {
      final allKeys = _box.getKeys();
      for (final key in allKeys) {
        _box.remove(key);
      }
    } catch (e) {
      print('Error clearing all keys: $e');
    }
    
    // Reset all reactive variables
    totalPoints.value = 0;
    availableBudget.value = ScoringSystem.leagueBudget;
    transactions.clear();
    
    // Also clear team data if available
    try {
      final teamController = Get.find<TeamController>();
      teamController.clearAllData();
    } catch (e) {
      print('Could not clear team data: $e');
    }
    
    print('Nuclear reset completed - all data cleared');
  }

  void _restoreFromStorage() {
    totalPoints.value = _box.read(_pointsKey) ?? 0;
  }

  void _restoreBudgetFromStorage() {
    availableBudget.value = _box.read(_budgetKey) ?? ScoringSystem.leagueBudget;
  }

  void _restoreTransactionsFromStorage() {
    final raw = _box.read(_transactionsKey);
    if (raw is List) {
      try {
        final List<dynamic> list = raw;
        final transactionList = <PointsTransaction>[];
        
        for (final item in list) {
          try {
            // Handle migration from old PointsTransaction to ScoreTransaction
            if (item is Map<String, dynamic>) {
              // Check if this is an old transaction format
              if (item.containsKey('points')) {
                // Migrate old PointsTransaction to ScoreTransaction
                final migratedTransaction = PointsTransaction(
                  id: item['id'] as String? ?? DateTime.now().millisecondsSinceEpoch.toString(),
                  type: _migrateTransactionType(item['type'] as String? ?? 'award'),
                  points: (item['points'] as num?)?.toInt() ?? 0,
                  reason: item['reason'] as String? ?? 'Migrated',
                  source: item['source'] as String?,
                  timestamp: item['timestamp'] != null 
                      ? DateTime.tryParse(item['timestamp'] as String) ?? DateTime.now()
                      : DateTime.now(),
                );
                transactionList.add(migratedTransaction);
              } else if (item.containsKey('scores')) {
                // New ScoreTransaction format
                final transaction = PointsTransaction.fromJson(Map<String, dynamic>.from(item));
                transactionList.add(transaction);
              } else {
                // Unknown format, skip it
                print('Skipping transaction with unknown format: $item');
              }
            }
          } catch (e) {
            print('Error processing transaction: $e');
            // Skip corrupted transactions
          }
        }
        
        // Clear the current list and assign new data
        transactions.clear();
        transactions.assignAll(transactionList);
        
        // If we migrated any transactions, persist the new format
        if (transactionList.isNotEmpty) {
          _persistTransactionsToStorage();
        }
      } catch (e) {
        print('Error restoring transactions: $e');
        // Clear corrupted data and start fresh
        transactions.clear();
        _box.remove(_transactionsKey);
      }
    } else {
      // No transactions stored, ensure list is empty
      transactions.clear();
    }
  }

  /// Migrate old transaction type strings to new enum values
  TransactionType _migrateTransactionType(String oldType) {
    switch (oldType.toLowerCase()) {
      case 'award':
        return TransactionType.award;
      case 'deduction':
        return TransactionType.deduction;
      case 'spend':
        return TransactionType.spend;
      case 'refund':
        return TransactionType.refund;
      default:
        return TransactionType.award;
    }
  }

  void _persistTransactionsToStorage() {
    final data = transactions.map((t) => t.toJson()).toList();
    _box.write(_transactionsKey, data);
  }

  /// Clear all points data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] PointsController: Clearing all points data...');
      
      // Clear all reactive variables
      totalPoints.value = 0;
      availableBudget.value = ScoringSystem.leagueBudget;
      transactions.clear();
      
      // Clear local storage
      _box.remove(_pointsKey);
      _box.remove(_budgetKey);
      _box.remove(_transactionsKey);
      
      print('[SUCCESS] PointsController: All points data cleared');
    } catch (e) {
      print('[ERROR] PointsController: Error clearing data: $e');
    }
  }
}

/// Represents a points transaction
class PointsTransaction {
  final String id;
  final TransactionType type;
  final int points; // Can be negative for deductions/spending
  final String reason;
  final String? source;
  final DateTime timestamp;

  const PointsTransaction({
    required this.id,
    required this.type,
    required this.points,
    required this.reason,
    this.source,
    required this.timestamp,
  });

  factory PointsTransaction.fromJson(Map<String, dynamic> json) {
    return PointsTransaction(
      id: json['id'] as String,
      type: TransactionType.values.firstWhere(
        (e) => e.toString() == 'TransactionType.${json['type']}',
        orElse: () => TransactionType.award,
      ),
      points: json['points'] as int,
      reason: json['reason'] as String,
      source: json['source'] as String?,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.toString().split('.').last,
      'points': points,
      'reason': reason,
      'source': source,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// Get display text for the transaction
  String get displayText {
    switch (type) {
      case TransactionType.award:
      case TransactionType.refund:
      case TransactionType.teamPerformance:
      case TransactionType.teamBonus:
      case TransactionType.signupBonus:
      case TransactionType.draftBonus:
        return '+$points';
      case TransactionType.deduction:
      case TransactionType.spend:
        return '-${points.abs()}';
    }
  }

  /// Get transaction color
  Color get transactionColor {
    switch (type) {
      case TransactionType.award:
      case TransactionType.refund:
      case TransactionType.teamPerformance:
      case TransactionType.teamBonus:
      case TransactionType.signupBonus:
      case TransactionType.draftBonus:
        return Colors.green;
      case TransactionType.deduction:
      case TransactionType.spend:
        return Colors.red;
    }
  }

  /// Get transaction icon
  IconData get transactionIcon {
    switch (type) {
      case TransactionType.award:
        return Icons.add_circle;
      case TransactionType.deduction:
        return Icons.remove_circle;
      case TransactionType.spend:
        return Icons.shopping_cart;
      case TransactionType.refund:
        return Icons.undo;
      case TransactionType.teamPerformance:
        return Icons.sports_soccer;
      case TransactionType.teamBonus:
        return Icons.emoji_events;
      case TransactionType.signupBonus:
        return Icons.star;
      case TransactionType.draftBonus:
        return Icons.sports_soccer;
    }
  }
}

/// Types of transactions
enum TransactionType {
  award,      // Points awarded (referrals, achievements)
  deduction,  // Points deducted (penalties)
  spend,      // Points spent on team building
  refund,     // Points refunded from team building
  teamPerformance, // Points earned from team performance
  teamBonus,  // Bonus points for team achievements
  signupBonus, // Points awarded on signup
  draftBonus, // Points awarded when drafting team
}


