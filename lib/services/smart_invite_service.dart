import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import '../utils/clipboard_util.dart';
import 'qr_sharing_handler.dart';
import '../config/app_config.dart';
import 'toast_service.dart';
import '../controllers/referral_controller.dart';
import 'auth_service.dart';

class SmartInviteService extends GetxController {
  // Debug logging
  static const bool _enableDebugLogging = true;

  void _log(String message) {
    if (_enableDebugLogging) {
      debugPrint('[INFO] [SmartInviteService] $message');
    }
  }

  @override
  void onInit() {
    super.onInit();
    _log('Service initialized');
    _log('Web Landing Page URL: ${AppConfig.webLandingPageUrl}');
  }

  /// Invite message template
  String _getInviteMessage(String inviteCode, String inviteLink) {
    return 'Join me on GoSpeed Hub!\n\n'
        'Use my invite code: $inviteCode\n\n'
        'Download the App or Signup at: $inviteLink\n\n'
        'Enter the invite code when signing up to get bonus points!';
  }

  /// Share invite
  Future<void> shareInvite({String? customMessage}) async {
    _log('Sharing invite via centralized hub');
    try {
      final authService = Get.find<AuthService>();
      final currentUser = authService.currentUser;

      String? inviteCode;
      try {
        if (Get.isRegistered<ReferralController>()) {
          final referralController = Get.find<ReferralController>();
          inviteCode = referralController.stats.value?.inviteCode;
        }
      } catch (e) {
        _log('ReferralController error: $e');
      }

      if (currentUser == null || inviteCode == null || inviteCode.isEmpty) {
        _log('Sharing failed: User or invite code missing');
        ToastService.showError('Invite information not available yet.');
        return;
      }

      final inviteLink = generateSmartInviteLink(inviteCode);
      final message =
          customMessage ?? _getInviteMessage(inviteCode, inviteLink);

      if (kIsWeb) {
        await Clipboard.setData(ClipboardData(text: message));
        _log('Invite copied to clipboard for web');
        ToastService.showCopyToast('Invite copied');
        return;
      }

      _log('Opening share sheet with message: $message');
      final result = await Share.share(
        message,
        subject: 'Join me on GoSpeed Hub!',
      );

      if (result.status == ShareResultStatus.dismissed ||
          result.status == ShareResultStatus.unavailable) {
        _log('Share ended without confirmed action: ${result.status}');
        return;
      }
    } catch (e) {
      final error = e.toString().toLowerCase();
      final isUserDismiss =
          error.contains('aborted') ||
          error.contains('cancel') ||
          error.contains('dismiss');

      if (isUserDismiss) {
        _log('Share cancelled by user: $e');
        return;
      }

      _log('Error in shareInvite: $e');
      ToastService.showError('Couldn\'t share the invite. Try again.');
    }
  }

  /// Copy invite link
  Future<void> copyInviteLink() async {
    _log('Copying invite link to clipboard');
    try {
      String? inviteCode;
      try {
        if (Get.isRegistered<ReferralController>()) {
          final referralController = Get.find<ReferralController>();
          inviteCode = referralController.stats.value?.inviteCode;
        }
      } catch (_) {}

      if (inviteCode == null || inviteCode.isEmpty) {
        ToastService.showError('Invite code not available.');
        return;
      }

      final inviteLink = generateSmartInviteLink(inviteCode);
      await Clipboard.setData(ClipboardData(text: inviteLink));
      _log('Link copied: $inviteLink');
      ToastService.showCopyToast('Link copied');
    } catch (e) {
      _log('Error copying link: $e');
      ToastService.showError('Failed to copy link.');
    }
  }

  /// Copy invite code
  Future<void> copyInviteCode() async {
    _log('Copying invite code to clipboard');
    try {
      String? inviteCode;
      try {
        if (Get.isRegistered<ReferralController>()) {
          final referralController = Get.find<ReferralController>();
          inviteCode = referralController.stats.value?.inviteCode;
        }
      } catch (_) {}

      if (inviteCode == null || inviteCode.isEmpty) {
        ToastService.showError('Invite code not available.');
        return;
      }

      await Clipboard.setData(ClipboardData(text: inviteCode));
      _log('Code copied: $inviteCode');
      ToastService.showCopyToast('Invite code copied');
    } catch (e) {
      _log('Error copying code: $e');
      ToastService.showError('Failed to copy code.');
    }
  }

  /// Link generation
  String generateSmartInviteLink(String inviteCode) {
    // Ensure the base URL has a trailing slash for deep link intercepting
    String baseUrl = AppConfig.dynamicBaseUrl;
    if (!baseUrl.endsWith('/')) baseUrl += '/';
    
    return '$baseUrl?code=${Uri.encodeComponent(inviteCode)}';
  }

  /// Backward compatibility share method
  Future<void> shareSmartInviteLink({
    required String referrerId,
    String? inviteCode,
    String? customMessage,
  }) async {
    await shareInvite(customMessage: customMessage);
  }

  /// QR code data generator
  String generateQRCodeData(String inviteCode) {
    return generateSmartInviteLink(inviteCode);
  }

  /// Link validation
  bool isValidInviteLink(String link) {
    try {
      final uri = Uri.parse(link);
      return uri.host.contains('gospeedhub.com') &&
          uri.queryParameters.containsKey('code');
    } catch (e) {
      return false;
    }
  }

  /// Invite code extraction
  String? extractInviteCode(String link) {
    try {
      final uri = Uri.parse(link);
      return uri.queryParameters['code'];
    } catch (e) {
      return null;
    }
  }

  /// Capture and share QR code as image
  Future<void> captureAndShareQRCode(GlobalKey qrKey) async {
    _log('Capturing and sharing QR code');
    try {
      final boundary = qrKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        _log('Capture failed: Boundary not found');
        return;
      }

      // Ensure the QR code is fully attached to the widget tree
      if (boundary.attached == false) {
        _log('Waiting for boundary to attach');
        await Future.delayed(const Duration(milliseconds: 50));
      }

      final qrImage = await boundary.toImage(pixelRatio: 3.0);
      
      // Composite the "Digital Card" with the caption text
      final String caption = 'Scan this QR code to join me on GoSpeed Hub!';
      final combinedImage = await _compositeInviteCard(qrImage, caption);
      
      final byteData = await combinedImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        _log('Capture failed: ByteData null');
        return;
      }

      final bytes = byteData.buffer.asUint8List();

      // Unified platform-agnostic sharing
      await QRSharingHandler.shareImage(
        bytes,
        text: caption,
      );
    } catch (e) {
      _log('Error capturing QR code: $e');
      ToastService.showError('Couldn\'t share the QR code. Try again.');
    }
  }

  /// Programmaticly create an "Invite Card" with QR code and text
  Future<ui.Image> _compositeInviteCard(ui.Image qrImage, String text) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    const double padding = 60.0;
    const double verticalSpacing = 40.0;
    const double textHeight = 80.0;

    final double width = qrImage.width.toDouble() + (padding * 2);
    final double height =
        qrImage.height.toDouble() + (padding * 2) + verticalSpacing + textHeight;

    // 1. Draw Background
    final paint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);

    // 2. Draw QR Image
    canvas.drawImage(qrImage, const Offset(padding, padding), Paint());

    // 3. Draw Text
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xFF000000),
          fontSize: 36.0,
          fontWeight: FontWeight.bold,
          fontFamily: 'Inter',
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    textPainter.layout(maxWidth: qrImage.width.toDouble());
    
    final double textX = padding + (qrImage.width - textPainter.width) / 2;
    final double textY = padding + qrImage.height.toDouble() + verticalSpacing;
    
    textPainter.paint(canvas, Offset(textX, textY));

    final picture = recorder.endRecording();
    return await picture.toImage(width.toInt(), height.toInt());
  }

  /// Data cleanup
  void clearAllData() {
    _log('Clearing service data (stateless)');
  }
}
