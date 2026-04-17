import 'dart:typed_data';
import 'qr_sharing_handler_stub.dart'
    if (dart.library.html) 'qr_sharing_handler_web.dart'
    if (dart.library.io) 'qr_sharing_handler_mobile.dart';

/// Utility class for sharing QR code images that are platform-specific
class QRSharingHandler {
  /// Save and share QR code image
  /// On mobile, it saves to temp file and shares via share sheet
  /// On web, it's not supported as requirement is to copy to clipboard instead
  static Future<void> shareImage(Uint8List bytes, {String? text}) async {
    await saveAndShareImage(bytes, text: text);
  }
}
