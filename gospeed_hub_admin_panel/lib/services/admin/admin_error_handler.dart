import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'dart:convert';
import '../toast_service.dart';

/// Centralized error handler for admin panel
/// Provides user-friendly error messages for all admin operations
class AdminErrorHandler {
  /// Handle and display error messages in a user-friendly way
  static void handleError(dynamic error, {String? context}) {
    final message = getErrorMessage(error, context: context);
    ToastService.showError(message);
  }

  /// Get user-friendly error message from any error type
  static String getErrorMessage(dynamic error, {String? context}) {
    // Handle HTTP errors
    if (error is Exception && error.toString().contains('HTTP')) {
      return _getHttpErrorMessage(error);
    }

    // Handle Firebase Auth errors
    if (error is FirebaseAuthException) {
      return _getFirebaseAuthErrorMessage(error);
    }

    // Handle Firestore errors
    if (error is FirebaseException) {
      return _getFirestoreErrorMessage(error);
    }

    // Handle Firebase Functions errors
    if (error is FirebaseFunctionsException) {
      return _getFirebaseFunctionsErrorMessage(error);
    }
    // Get raw error string for keyword matching
    final errorString = error.toString().toLowerCase();

    // Handle authentication errors (High Priority)
    if (errorString.contains('user not authenticated') ||
        errorString.contains('unauthorized') ||
        errorString.contains('401') ||
        errorString.contains('expired')) {
      return 'Your session has expired. Please log in again.';
    }

    // Handle permission errors
    if (errorString.contains('permission') ||
        errorString.contains('403') ||
        errorString.contains('access denied') ||
        errorString.contains('forbidden')) {
      return 'You don\'t have permission to perform this action. Please contact a super admin.';
    }

    // Handle network errors
    if (errorString.contains('network') || 
        errorString.contains('connection') ||
        errorString.contains('socketexception') ||
        errorString.contains('failed host lookup')) {
      return 'Unable to connect to the server. Please check your internet connection and try again.';
    }

    // Handle timeout errors
    if (errorString.contains('timeout') || errorString.contains('timed out')) {
      return 'Request took too long. Please try again.';
    }

    // Handle Firebase Functions internal errors
    if (errorString.contains('firebase_functions/internal') ||
        errorString.contains('[firebase_functions/internal]')) {
      return 'An internal server error occurred. Please check the function logs or try again later.';
    }

    // Handle server errors
    if (errorString.contains('500') ||
        errorString.contains('server error') ||
        errorString.contains('internal server')) {
      return 'A server error occurred. Please try again later or contact support.';
    }

    // Handle not found errors
    if (errorString.contains('404') ||
        errorString.contains('not found')) {
      return context != null 
          ? '$context not found. It may have been deleted.'
          : 'The requested item could not be found.';
    }

    // Handle validation errors (Low Priority)
    if (errorString.contains('validation') ||
        errorString.contains('format') ||
        (errorString.contains('invalid') && !errorString.contains('token') && !errorString.contains('session'))) {
      return 'Invalid data provided. Please check your input and try again.';
    }

    // Handle quota/limit errors
    if (errorString.contains('quota') ||
        errorString.contains('limit') ||
        errorString.contains('too many')) {
      return 'Operation limit reached. Please try again later.';
    }

    // Handle "already exists" errors
    if (errorString.contains('already exists') || errorString.contains('already-exists')) {
      if (context != null && context.contains('admin user')) {
        // Extract email if present in error message
        final emailMatch = RegExp(r'email\s+([^\s]+)').firstMatch(errorString);
        if (emailMatch != null) {
          return 'An admin user with email ${emailMatch.group(1)} already exists.';
        }
        return 'An admin user with this email already exists. Please use a different email.';
      }
      return 'This item already exists. Please try again with different information.';
    }

    // Handle context-specific messages
    if (context != null) {
      return 'Failed to $context. Please try again.';
    }

    // Default error message - strip technical details
    final errorMessage = error.toString();
    
    // Try to extract a meaningful message
    if (errorMessage.contains(':')) {
      final parts = errorMessage.split(':');
      if (parts.length > 1) {
        final cleanMessage = parts.last.trim();
        // Don't show technical stack traces or file paths
        if (!cleanMessage.contains('Exception') &&
            !cleanMessage.contains('Error') &&
            !cleanMessage.contains('/') &&
            !cleanMessage.contains('at ')) {
          return cleanMessage;
        }
      }
    }

    // Final fallback
    return 'An unexpected error occurred. Please try again or contact support if the problem persists.';
  }

  /// Get user-friendly message for HTTP errors
  static String _getHttpErrorMessage(Exception error) {
    final errorString = error.toString();
    
    if (errorString.contains('HTTP 401')) {
      return 'Your session has expired. Please log in again.';
    }
    
    if (errorString.contains('HTTP 403')) {
      return 'You don\'t have permission to access this resource.';
    }
    
    if (errorString.contains('HTTP 404')) {
      return 'The requested resource could not be found.';
    }
    
    if (errorString.contains('HTTP 500') || errorString.contains('HTTP 502') || errorString.contains('HTTP 503')) {
      return 'Server error occurred. Please try again later.';
    }
    
    if (errorString.contains('HTTP 400')) {
      return 'Invalid request. Please check your input and try again.';
    }

    // Try to extract message from error string
    final match = RegExp(r'HTTP \d+: (.+?)(?:$|\n|Exception)').firstMatch(errorString);
    if (match != null && match.groupCount > 0) {
      final extractedMessage = match.group(1)?.trim();
      if (extractedMessage != null && 
          !extractedMessage.contains('Exception') &&
          !extractedMessage.contains('Error')) {
        return extractedMessage;
      }
    }

    return 'Unable to complete the request. Please try again.';
  }

  /// Get user-friendly message for Firebase Auth errors
  static String _getFirebaseAuthErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'user-not-found':
        return 'No account found with this email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-email':
        return 'Invalid email address format.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password is too weak. Please choose a stronger password.';
      case 'operation-not-allowed':
        return 'This operation is not allowed. Please contact support.';
      case 'requires-recent-login':
        return 'Please log out and log back in to perform this action.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return error.message ?? 'Authentication error occurred. Please try again.';
    }
  }

  /// Get user-friendly message for Firestore errors
  static String _getFirestoreErrorMessage(FirebaseException error) {
    switch (error.code) {
      case 'permission-denied':
        return 'You don\'t have permission to access this data.';
      case 'not-found':
        return 'The requested data could not be found.';
      case 'unavailable':
        return 'Service temporarily unavailable. Please try again later.';
      case 'deadline-exceeded':
        return 'Request timed out. Please try again.';
      case 'already-exists':
        return 'This item already exists.';
      case 'resource-exhausted':
        return 'Operation limit reached. Please try again later.';
      case 'failed-precondition':
        return 'Operation cannot be completed. Please refresh and try again.';
      case 'aborted':
        return 'Operation was cancelled. Please try again.';
      case 'out-of-range':
        return 'Invalid data range. Please check your input.';
      case 'unimplemented':
        return 'This feature is not available yet.';
      case 'internal':
        return 'An internal error occurred. Please try again later.';
      case 'data-loss':
        return 'Data error occurred. Please try again.';
      default:
        return error.message ?? 'Database error occurred. Please try again.';
    }
  }

  /// Get user-friendly message for Firebase Functions errors
  static String _getFirebaseFunctionsErrorMessage(FirebaseFunctionsException error) {
    // First, try to extract meaningful message from error.message or details
    String? extractedMessage;
    
    // Try to get message from error.message first
    if (error.message != null && error.message!.isNotEmpty) {
      final msg = error.message!;
      // Clean up technical prefixes
      String cleaned = msg.replaceAll(RegExp(r'Exception:?\s*'), '');
      cleaned = cleaned.replaceAll(RegExp(r'Error:?\s*'), '');
      cleaned = cleaned.trim();
      
      // If message looks user-friendly (doesn't contain technical terms), use it
      if (cleaned.isNotEmpty && 
          !cleaned.toLowerCase().contains('exception') && 
          !cleaned.toLowerCase().contains('error') &&
          !cleaned.contains('FunctionError')) {
        extractedMessage = cleaned;
      } else if (cleaned.contains(':')) {
        // Try to extract the meaningful part after colon
        final parts = cleaned.split(':');
        if (parts.length > 1) {
          final afterColon = parts.skip(1).join(':').trim();
          if (afterColon.isNotEmpty && 
              !afterColon.toLowerCase().contains('exception') && 
              !afterColon.toLowerCase().contains('error')) {
            extractedMessage = afterColon;
          }
        }
      }
    }
    
    // Try to extract from details if message extraction failed
    if (extractedMessage == null || extractedMessage.isEmpty) {
      final details = error.details;
      if (details != null) {
        final detailsStr = details.toString();
        if (detailsStr.isNotEmpty) {
          String cleaned = detailsStr.replaceAll(RegExp(r'Exception:?\s*'), '');
          cleaned = cleaned.replaceAll(RegExp(r'Error:?\s*'), '');
          cleaned = cleaned.trim();
          if (cleaned.isNotEmpty && 
              !cleaned.toLowerCase().contains('exception') && 
              !cleaned.toLowerCase().contains('error')) {
            extractedMessage = cleaned;
          }
        }
      }
    }
    
    // Check the code and return appropriate message
    switch (error.code) {
      case 'internal':
        // Use extracted message if available, otherwise use default
        return extractedMessage ?? 'An internal server error occurred. Please check the function logs or try again later.';
      case 'not-found':
        return 'The requested function could not be found.';
      case 'permission-denied':
        return 'You don\'t have permission to call this function.';
      case 'unauthenticated':
        return 'You must be authenticated to perform this action.';
      case 'invalid-argument':
        return extractedMessage ?? error.message ?? 'Invalid arguments provided. Please check your input.';
      case 'deadline-exceeded':
        return 'The function call timed out. Please try again.';
      case 'already-exists':
        return extractedMessage ?? 'This resource already exists.';
      case 'resource-exhausted':
        return 'Service quota exceeded. Please try again later.';
      case 'failed-precondition':
        return extractedMessage ?? 'Operation cannot be completed. Please try again.';
      case 'aborted':
        return 'Operation was cancelled. Please try again.';
      case 'out-of-range':
        return 'Value is out of acceptable range.';
      case 'unimplemented':
        return 'This function is not implemented yet.';
      case 'unavailable':
        return 'Service is temporarily unavailable. Please try again later.';
      default:
        // Use extracted message if available, otherwise use error code
        return extractedMessage ?? 
               error.message ?? 
               'A function error occurred: ${error.code}. Please try again.';
    }
  }

  /// Handle API response errors
  static String getApiErrorMessage(http.Response response, {String? defaultMessage}) {
    try {
      final body = response.body;
      if (body.isNotEmpty) {
        // Try to parse JSON error message
        final json = jsonDecode(body) as Map<String, dynamic>?;
        if (json != null) {
          if (json.containsKey('error') && json['error'] != null) {
            return json['error'].toString();
          }
          if (json.containsKey('message') && json['message'] != null) {
            return json['message'].toString();
          }
        }
      }
    } catch (_) {
      // If parsing fails, fall through to status code handling
    }

    // Handle by status code
    switch (response.statusCode) {
      case 400:
        return 'Invalid request. Please check your input and try again.';
      case 401:
        return 'Your session has expired. Please log in again.';
      case 403:
        return 'You don\'t have permission to perform this action.';
      case 404:
        return 'The requested resource could not be found.';
      case 429:
        return 'Too many requests. Please wait a moment and try again.';
      case 500:
      case 502:
      case 503:
        return 'Server error occurred. Please try again later.';
      default:
        return defaultMessage ?? 'Request failed. Please try again.';
    }
  }

  /// Extract user-friendly message from exception
  static String extractUserFriendlyMessage(dynamic error) {
    if (error == null) {
      return 'An unknown error occurred.';
    }

    // If it's already a string, try to clean it
    if (error is String) {
      // Remove technical prefixes
      String cleaned = error.replaceAll(RegExp(r'Exception:?\s*'), '');
      cleaned = cleaned.replaceAll(RegExp(r'Error:?\s*'), '');
      
      // Remove file paths
      cleaned = cleaned.replaceAll(RegExp(r'file:///[^\s]+'), '');
      
      // Remove stack trace indicators
      cleaned = cleaned.split('\n').first.trim();
      
      // Don't return empty strings
      if (cleaned.isEmpty) {
        return 'An error occurred.';
      }
      
      return cleaned;
    }

    return getErrorMessage(error);
  }
}

