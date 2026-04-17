import 'dart:html' as html;
import 'dart:js_util' as js_util;
import 'dart:typed_data';

/// Web implementation for copying image bytes to clipboard
Future<void> copyImageBytesToClipboard(Uint8List bytes, {String? text}) async {
  try {
    final clipboard = js_util.getProperty(html.window.navigator, 'clipboard');

    if (clipboard == null || !js_util.hasProperty(html.window, 'ClipboardItem')) {
      throw Exception('Clipboard API or ClipboardItem is not supported in this browser.');
    }

    final blob = html.Blob([bytes.buffer], 'image/png');
    final promise = js_util.getProperty(html.window, 'Promise');
    final data = js_util.newObject();

    js_util.setProperty(
      data,
      'image/png',
      js_util.callMethod(promise, 'resolve', [blob]),
    );

    if (text != null && text.isNotEmpty) {
      final textBlob = html.Blob([text], 'text/plain');
      js_util.setProperty(
        data,
        'text/plain',
        js_util.callMethod(promise, 'resolve', [textBlob]),
      );
    }

    final clipboardItem = js_util.callConstructor(
      js_util.getProperty(html.window, 'ClipboardItem'),
      [data],
    );

    await js_util.promiseToFuture(
      js_util.callMethod(clipboard, 'write', [[clipboardItem]]),
    );
  } catch (e) {
    print('Error copying image to clipboard: $e');
    print('Reminder: Clipboard API requires HTTPS and a direct user gesture (click).');
    rethrow;
  }
}
