import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../theme/theme.dart';

class WeeklyEndpointsScreen extends StatefulWidget {
  const WeeklyEndpointsScreen({super.key});

  @override
  State<WeeklyEndpointsScreen> createState() => _WeeklyEndpointsScreenState();
}

class _WeeklyEndpointsScreenState extends State<WeeklyEndpointsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceSoft,
      appBar: AppBar(
        title: const Text(
          'Weekly Endpoints',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            _buildHeaderCard(),
            const SizedBox(height: 16),
            
            // Weekly Points Assignment Section
            _buildSectionCard(
              'Weekly Points Assignment',
              Icons.science,
              Colors.blue,
              [
                _buildActionButton(
                  'Test Weekly Points Assignment',
                  Icons.science,
                  () => _testWeeklyPointsAssignment(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Pause Assignment',
                  Icons.pause,
                  () => _pauseAssignment(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Resume Assignment',
                  Icons.play_arrow,
                  () => _resumeAssignment(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Stop Assignment',
                  Icons.stop,
                  () => _stopAssignment(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Check Status',
                  Icons.info,
                  () => _checkAssignmentStatus(),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Standings Section
            _buildSectionCard(
              'Standings Management',
              Icons.emoji_events,
              Colors.green,
              [
                _buildActionButton(
                  'Calculate Real Standings',
                  Icons.emoji_events,
                  () => _calculateRealStandings(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Generate Mock Standings',
                  Icons.sports_soccer,
                  () => _generateMockStandings(),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Team Scores Section
            _buildSectionCard(
              'Team Scores Management',
              Icons.sports_score,
              Colors.purple,
              [
                _buildActionButton(
                  'Calculate Team Score',
                  Icons.sports_score,
                  () => _calculateTeamScore(),
                ),
                const SizedBox(height: 12),
                _buildActionButton(
                  'Calculate All Team Scores',
                  Icons.group,
                  () => _calculateAllTeamScores(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.accentColor, AppTheme.accentColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentColor.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.admin_panel_settings,
                color: Colors.white,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Weekly Endpoints Control',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Manage weekly points assignment and standings calculation',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white70, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'All endpoints require week number input for operation',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(String title, IconData icon, Color color, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: AppTheme.accentColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.accentColor.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.accentColor, size: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.accentColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              color: AppTheme.accentColor,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  /// Show week input dialog for weekly endpoints
  void _showWeekInputDialog(String title, Function(int) onConfirm) {
    final TextEditingController weekController = TextEditingController();
    
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.calendar_today, color: AppTheme.accentColor, size: 24),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Enter the week number for this operation:',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: weekController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Week Number',
                hintText: 'e.g., 1, 2, 3...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: Icon(Icons.calendar_today),
              ),
              autofocus: true,
            ),
            const SizedBox(height: 8),
            Text(
              'Note: Week numbers should be between 1 and 38',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final weekText = weekController.text.trim();
              if (weekText.isEmpty) {
                Get.snackbar(
                  'Error',
                  'Please enter a week number',
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
                return;
              }
              
              final week = int.tryParse(weekText);
              if (week == null || week < 1 || week > 38) {
                Get.snackbar(
                  'Error',
                  'Please enter a valid week number (1-38)',
                  backgroundColor: Colors.red,
                  colorText: Colors.white,
                );
                return;
              }
              
              Get.back(); // Close dialog
              onConfirm(week); // Execute the callback with the week number
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  /// Test method for weekly points assignment endpoint
  Future<void> _testWeeklyPointsAssignment() async {
    _showWeekInputDialog('Test Weekly Points Assignment', (week) async {
      try {
        // Show loading dialog
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        // Get user token
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          Get.back(); // Close loading dialog
          Get.snackbar(
            'Error',
            'User not authenticated',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final token = await user.getIdToken();
        
        // Test the endpoint
        final response = await http.post(
          Uri.parse('http://192.168.1.186:5000/api/weekly/assign-player-points/$week'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'season': '2025/26',
          }),
        );

        Get.back(); // Close loading dialog

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final result = data['data'];
            Get.snackbar(
              '[SUCCESS] Operation completed successfully',
              'Weekly points assigned for Week $week!\n'
              'Players: ${result['totalPlayers']}\n'
              'Successful: ${result['successful']}\n'
              'Errors: ${result['errors']}',
              backgroundColor: Colors.green,
              colorText: Colors.white,
              duration: const Duration(seconds: 5),
            );
          } else {
            Get.snackbar(
              'Error',
              'Failed: ${data['error']}',
              backgroundColor: Colors.red,
              colorText: Colors.white,
            );
          }
        } else {
          final error = jsonDecode(response.body);
          Get.snackbar(
            'Error',
            'HTTP ${response.statusCode}: ${error['error'] ?? 'Unknown error'}',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.back(); // Close loading dialog
        Get.snackbar(
          'Error',
          'Network error: $e',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    });
  }

  /// Calculate real standings based on user teams
  Future<void> _calculateRealStandings() async {
    _showWeekInputDialog('Calculate Real Standings', (week) async {
      try {
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          Get.back();
          Get.snackbar(
            'Error',
            'User not authenticated',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final token = await user.getIdToken();

        final response = await http.post(
          Uri.parse('http://192.168.1.186:5000/api/weekly/calculate-real-standings/$week'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'season': '2025/26',
          }),
        );

        Get.back();

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final result = data['data'];
            Get.snackbar(
              '[SUCCESS] Operation completed successfully',
              'Real standings calculated for Week $week!\n'
              'Teams: ${result['totalParticipants']}\n'
              'Average Points: ${result['averagePoints'].toStringAsFixed(1)}\n'
              'Processed: ${result['processedCount']}',
              backgroundColor: Colors.green,
              colorText: Colors.white,
              duration: const Duration(seconds: 5),
            );
          } else {
            Get.snackbar(
              'Error',
              'Failed: ${data['error']}',
              backgroundColor: Colors.red,
              colorText: Colors.white,
            );
          }
        } else {
          final error = jsonDecode(response.body);
          Get.snackbar(
            'Error',
            'HTTP ${response.statusCode}: ${error['error'] ?? 'Unknown error'}',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.back();
        Get.snackbar(
          'Error',
          'Network error: $e',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    });
  }

  /// Generate mock standings for testing
  Future<void> _generateMockStandings() async {
    _showWeekInputDialog('Generate Mock Standings', (week) async {
      try {
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          Get.back();
          Get.snackbar(
            'Error',
            'User not authenticated',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final token = await user.getIdToken();

        final response = await http.post(
          Uri.parse('http://192.168.1.186:5000/api/weekly/generate-mock-standings/$week'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'season': '2025/26',
          }),
        );

        Get.back();

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final result = data['data'];
            Get.snackbar(
              '[SUCCESS] Operation completed successfully',
              'Mock standings generated for Week $week!\n'
              'Teams: ${result['totalParticipants']}\n'
              'Average Points: ${result['averagePoints'].toStringAsFixed(1)}',
              backgroundColor: Colors.green,
              colorText: Colors.white,
              duration: const Duration(seconds: 5),
            );
          } else {
            Get.snackbar(
              'Error',
              'Failed: ${data['error']}',
              backgroundColor: Colors.red,
              colorText: Colors.white,
            );
          }
        } else {
          final error = jsonDecode(response.body);
          Get.snackbar(
            'Error',
            'HTTP ${response.statusCode}: ${error['error'] ?? 'Unknown error'}',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.back();
        Get.snackbar(
          'Error',
          'Network error: $e',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    });
  }

  /// Pause the weekly points assignment process
  Future<void> _pauseAssignment() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated', backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      final token = await user.getIdToken();
      final response = await http.post(
        Uri.parse('http://192.168.1.186:5000/api/weekly/pause-assignment'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'reason': 'Manual pause from app'}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          Get.snackbar('[PAUSED] Process paused', 'Assignment process paused successfully', backgroundColor: Colors.orange, colorText: Colors.white);
        } else {
          Get.snackbar('Error', 'Failed: ${data['error']}', backgroundColor: Colors.red, colorText: Colors.white);
        }
      } else {
        Get.snackbar('Error', 'HTTP ${response.statusCode}', backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Error', 'Network error: $e', backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  /// Resume the weekly points assignment process
  Future<void> _resumeAssignment() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated', backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      final token = await user.getIdToken();
      final response = await http.post(
        Uri.parse('http://192.168.1.186:5000/api/weekly/resume-assignment'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          Get.snackbar('[RESUMED] Process resumed', 'Assignment process resumed successfully', backgroundColor: Colors.green, colorText: Colors.white);
        } else {
          Get.snackbar('Error', 'Failed: ${data['error']}', backgroundColor: Colors.red, colorText: Colors.white);
        }
      } else {
        Get.snackbar('Error', 'HTTP ${response.statusCode}', backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Error', 'Network error: $e', backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  /// Stop the weekly points assignment process
  Future<void> _stopAssignment() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated', backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      final token = await user.getIdToken();
      final response = await http.post(
        Uri.parse('http://192.168.1.186:5000/api/weekly/stop-assignment'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          Get.snackbar('[STOPPED] Process stopped', 'Assignment process stopped successfully', backgroundColor: Colors.red, colorText: Colors.white);
        } else {
          Get.snackbar('Error', 'Failed: ${data['error']}', backgroundColor: Colors.red, colorText: Colors.white);
        }
      } else {
        Get.snackbar('Error', 'HTTP ${response.statusCode}', backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Error', 'Network error: $e', backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  /// Check the status of the weekly points assignment process
  Future<void> _checkAssignmentStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated', backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }

      final token = await user.getIdToken();
      final response = await http.get(
        Uri.parse('http://192.168.1.186:5000/api/weekly/assignment-status'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final status = data['data'];
          String statusText = 'Status: ${status['isRunning'] ? 'Running' : 'Stopped'}\n';
          if (status['isPaused']) {
            statusText += 'Paused: ${status['pauseReason']}\n';
          }
          if (status['currentProcess'] != null) {
            final process = status['currentProcess'];
            statusText += 'Gameweek: ${process['gameweek']}\n';
            statusText += 'Season: ${process['season']}\n';
            statusText += 'Status: ${process['status']}';
          }
          
          Get.snackbar('Status [STATUS]', statusText, backgroundColor: Colors.blue, colorText: Colors.white, duration: const Duration(seconds: 5));
        } else {
          Get.snackbar('Error', 'Failed: ${data['error']}', backgroundColor: Colors.red, colorText: Colors.white);
        }
      } else {
        Get.snackbar('Error', 'HTTP ${response.statusCode}', backgroundColor: Colors.red, colorText: Colors.white);
      }
    } catch (e) {
      Get.snackbar('Error', 'Network error: $e', backgroundColor: Colors.red, colorText: Colors.white);
    }
  }

  /// Calculate team score for a specific gameweek
  Future<void> _calculateTeamScore() async {
    _showWeekInputDialog('Calculate Team Score', (week) async {
      try {
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          Get.back();
          Get.snackbar(
            'Error',
            'User not authenticated',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final token = await user.getIdToken();
        
        final response = await http.post(
          Uri.parse('http://192.168.1.186:5000/api/team-scores/${user.uid}/calculate'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'gameweek': week,
            'season': '2025-26',
          }),
        );

        Get.back();

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final result = data['data'];
            final teamScore = result['teamScore'];
            Get.snackbar(
              '[SUCCESS] Operation completed successfully',
              'Team score calculated for Week $week!\n'
              'Total Score: ${teamScore['totalScore']}\n'
              'Starting XI: ${teamScore['startingXIPoints']}\n'
              'Bench: ${teamScore['benchPoints']}',
              backgroundColor: Colors.green,
              colorText: Colors.white,
              duration: const Duration(seconds: 5),
            );
          } else {
            Get.snackbar(
              'Error',
              'Failed: ${data['error']}',
              backgroundColor: Colors.red,
              colorText: Colors.white,
            );
          }
        } else {
          final error = jsonDecode(response.body);
          Get.snackbar(
            'Error',
            'HTTP ${response.statusCode}: ${error['error'] ?? 'Unknown error'}',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.back();
        Get.snackbar(
          'Error',
          'Network error: $e',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    });
  }

  /// Calculate team scores for all users
  Future<void> _calculateAllTeamScores() async {
    _showWeekInputDialog('Calculate All Team Scores', (week) async {
      try {
        Get.dialog(
          const Center(child: CircularProgressIndicator()),
          barrierDismissible: false,
        );

        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          Get.back();
          Get.snackbar(
            'Error',
            'User not authenticated',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
          return;
        }

        final token = await user.getIdToken();
        
        final response = await http.post(
          Uri.parse('http://192.168.1.186:5000/api/team-scores/calculate-all'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'gameweek': week,
            'season': '2025-26',
          }),
        );

        Get.back();

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['success'] == true) {
            final result = data['data'];
            final summary = result['summary'];
            Get.snackbar(
              '[SUCCESS] Operation completed successfully',
              'All team scores calculated for Week $week!\n'
              'Total Teams: ${summary['totalTeams']}\n'
              'Successful: ${summary['successful']}\n'
              'Errors: ${summary['errors']}',
              backgroundColor: Colors.green,
              colorText: Colors.white,
              duration: const Duration(seconds: 5),
            );
          } else {
            Get.snackbar(
              'Error',
              'Failed: ${data['error']}',
              backgroundColor: Colors.red,
              colorText: Colors.white,
            );
          }
        } else {
          final error = jsonDecode(response.body);
          Get.snackbar(
            'Error',
            'HTTP ${response.statusCode}: ${error['error'] ?? 'Unknown error'}',
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.back();
        Get.snackbar(
          'Error',
          'Network error: $e',
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    });
  }
}
