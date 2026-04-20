import 'dart:typed_data';

/// Web implementation for saveAndShareImage (handled by clipboard instead)
import '../utils/clipboard_util.dart';
import 'toast_service.dart';

/// Web implementation for saveAndShareImage (handled by clipboard)
Future<void> saveAndShareImage(Uint8List bytes, {String? text}) async {
  try {
    await ClipboardUtil.copyImageToClipboard(bytes, text: text);
    ToastService.showCopyToast('QR Code copied to clipboard');
  } catch (e) {
    ToastService.showError('Failed to copy QR code to clipboard.');
    rethrow;
  }
}
