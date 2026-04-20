import 'dart:typed_data';

/// Mobile implementation for copyImageBytesToClipboard (not used on mobile)
Future<void> copyImageBytesToClipboard(Uint8List bytes, {String? text}) async {
  throw UnsupportedError('Mobile should use native share sheet for images.');
}
