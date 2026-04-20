import 'dart:typed_data';
import 'clipboard_util_stub.dart'
    if (dart.library.html) 'clipboard_util_web.dart'
    if (dart.library.io) 'clipboard_util_mobile.dart';

/// Utility class for clipboard operations that are platform-specific
class ClipboardUtil {
  /// Copy image bytes and optional text/caption to the system clipboard
  /// On web, this uses the Clipboard API
  /// On other platforms, it throws UnsupportedError as they should use sharing instead
  static Future<void> copyImageToClipboard(Uint8List bytes, {String? text}) async {
    await copyImageBytesToClipboard(bytes, text: text);
  }
}
