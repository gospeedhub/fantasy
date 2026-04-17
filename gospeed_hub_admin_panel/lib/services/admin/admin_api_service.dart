import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:get/get.dart';
import '../../utils/network_config.dart';
import 'admin_error_handler.dart';
import 'admin_auth_service.dart';

/// Service for handling all admin API calls
/// Separates data layer from UI and business logic
class AdminApiService {
  String get baseUrl => NetworkConfig.backendUrl;

  /// Get authentication headers with admin token
  Future<Map<String, String>> _getHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Your session has expired. Please log in again.');
    }

    try {
      final token = await user.getIdToken();
      return {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
    } on FirebaseAuthException catch (e) {
      throw Exception(AdminErrorHandler.getErrorMessage(e));
    } catch (e) {
      throw Exception('Unable to authenticate. Please log in again.');
    }
  }

  /// Generic GET request
  Future<Map<String, dynamic>> get(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .get(Uri.parse('$baseUrl$endpoint'), headers: headers)
          .timeout(
            const Duration(seconds: 300),
            onTimeout: () {
              throw Exception('Request timed out. Please try again.');
            },
          );

      // Check for successful response
      if (response.statusCode == 200) {
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          return responseBody;
        } catch (e) {
          throw Exception('Invalid response format from server.');
        }
      } else {
        if (response.statusCode == 401) {
          try {
            if (Get.isRegistered<AdminAuthService>()) {
              Get.find<AdminAuthService>().logout();
            }
          } catch (_) {}
        }
        
        // Try to parse error message from response
        String errorMessage;
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage:
                responseBody['error'] ??
                responseBody['message'] ??
                'Failed to load data',
          );
        } catch (_) {
          errorMessage = AdminErrorHandler.getApiErrorMessage(response);
        }
        throw Exception(errorMessage);
      }
    } on Exception catch (e) {
      // Re-throw if it's already a user-friendly message
      if (e.toString().contains('timed out') ||
          e.toString().contains('session has expired') ||
          e.toString().contains('authenticate')) {
        rethrow;
      }
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'load data'),
      );
    } catch (e) {
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'load data'),
      );
    }
  }

  /// Generic POST request
  Future<Map<String, dynamic>> post(
    String endpoint,
    Map<String, dynamic>? body,
  ) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .post(
            Uri.parse('$baseUrl$endpoint'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(
            const Duration(seconds: 300),
            onTimeout: () {
              throw Exception('Request timed out. Please try again.');
            },
          );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          if (response.body.isEmpty) {
            return {
              'success': true,
              'message': 'Operation completed successfully',
            };
          }
          return jsonDecode(response.body) as Map<String, dynamic>;
        } catch (e) {
          // If JSON decode fails but status is success, return success message
          return {
            'success': true,
            'message': 'Operation completed successfully',
          };
        }
      } else {
        if (response.statusCode == 401) {
          try {
            if (Get.isRegistered<AdminAuthService>()) {
              Get.find<AdminAuthService>().logout();
            }
          } catch (_) {}
        }
        
        String errorMessage;
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage:
                responseBody['error'] ??
                responseBody['message'] ??
                'Failed to complete operation',
          );
        } catch (_) {
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage: 'Failed to save data',
          );
        }
        throw Exception(errorMessage);
      }
    } on Exception catch (e) {
      if (e.toString().contains('timed out') ||
          e.toString().contains('session has expired') ||
          e.toString().contains('authenticate')) {
        rethrow;
      }
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'save data'),
      );
    } catch (e) {
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'save data'),
      );
    }
  }

  /// Generic PUT request
  Future<Map<String, dynamic>> put(
    String endpoint,
    Map<String, dynamic>? body,
  ) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .put(
            Uri.parse('$baseUrl$endpoint'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(
            const Duration(seconds: 300),
            onTimeout: () {
              throw Exception('Request timed out. Please try again.');
            },
          );

      // Check for successful response
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) {
          return {'success': true, 'message': 'Updated successfully'};
        }
        try {
          return jsonDecode(response.body) as Map<String, dynamic>;
        } catch (e) {
          // If JSON decode fails but status is success, return success
          return {'success': true, 'message': 'Updated successfully'};
        }
      } else {
        if (response.statusCode == 401) {
          try {
            if (Get.isRegistered<AdminAuthService>()) {
              Get.find<AdminAuthService>().logout();
            }
          } catch (_) {}
        }
        
        String errorMessage;
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage:
                responseBody['error'] ??
                responseBody['message'] ??
                'Failed to update',
          );
        } catch (_) {
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage: 'Failed to update data',
          );
        }
        throw Exception(errorMessage);
      }
    } on Exception catch (e) {
      if (e.toString().contains('timed out') ||
          e.toString().contains('session has expired') ||
          e.toString().contains('authenticate')) {
        rethrow;
      }
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'update data'),
      );
    } catch (e) {
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'update data'),
      );
    }
  }

  /// Generic PATCH request
  Future<Map<String, dynamic>> patch(
    String endpoint,
    Map<String, dynamic>? body,
  ) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .patch(
            Uri.parse('$baseUrl$endpoint'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(
            const Duration(seconds: 300),
            onTimeout: () {
              throw Exception('Request timed out. Please try again.');
            },
          );

      // Check for successful response
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) {
          return {'success': true, 'message': 'Updated successfully'};
        }
        try {
          return jsonDecode(response.body) as Map<String, dynamic>;
        } catch (e) {
          // If JSON decode fails but status is success, return success
          return {'success': true, 'message': 'Updated successfully'};
        }
      } else {
        if (response.statusCode == 401) {
          try {
            if (Get.isRegistered<AdminAuthService>()) {
              Get.find<AdminAuthService>().logout();
            }
          } catch (_) {}
        }
        
        String errorMessage;
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage:
                responseBody['error'] ??
                responseBody['message'] ??
                'Failed to update',
          );
        } catch (_) {
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage: 'Failed to update data',
          );
        }
        throw Exception(errorMessage);
      }
    } on Exception catch (e) {
      if (e.toString().contains('timed out') ||
          e.toString().contains('session has expired') ||
          e.toString().contains('authenticate')) {
        rethrow;
      }
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'update data'),
      );
    } catch (e) {
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'update data'),
      );
    }
  }

  /// Generic DELETE request
  Future<Map<String, dynamic>> delete(String endpoint) async {
    try {
      final headers = await _getHeaders();
      final response = await http
          .delete(Uri.parse('$baseUrl$endpoint'), headers: headers)
          .timeout(
            const Duration(seconds: 300),
            onTimeout: () {
              throw Exception('Request timed out. Please try again.');
            },
          );

      // Check for successful response
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (response.body.isEmpty) {
          return {'success': true, 'message': 'Deleted successfully'};
        }
        try {
          return jsonDecode(response.body) as Map<String, dynamic>;
        } catch (e) {
          // If JSON decode fails but status is success, return success
          return {'success': true, 'message': 'Deleted successfully'};
        }
      } else {
        if (response.statusCode == 401) {
          try {
            if (Get.isRegistered<AdminAuthService>()) {
              Get.find<AdminAuthService>().logout();
            }
          } catch (_) {}
        }
        
        String errorMessage;
        try {
          final responseBody =
              jsonDecode(response.body) as Map<String, dynamic>;
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage:
                responseBody['error'] ??
                responseBody['message'] ??
                'Failed to delete',
          );
        } catch (_) {
          errorMessage = AdminErrorHandler.getApiErrorMessage(
            response,
            defaultMessage: 'Failed to delete item',
          );
        }
        throw Exception(errorMessage);
      }
    } on Exception catch (e) {
      if (e.toString().contains('timed out') ||
          e.toString().contains('session has expired') ||
          e.toString().contains('authenticate')) {
        rethrow;
      }
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'delete item'),
      );
    } catch (e) {
      throw Exception(
        AdminErrorHandler.getErrorMessage(e, context: 'delete item'),
      );
    }
  }
}
