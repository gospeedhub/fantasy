import 'dart:io' as io;
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Mobile implementation for saving and sharing an image
Future<void> saveAndShareImage(Uint8List bytes, {String? text}) async {
  final tempDir = await getTemporaryDirectory();
  final file = io.File('${tempDir.path}/invite_qr.png');
  await file.writeAsBytes(bytes);

  await Share.shareXFiles(
    [XFile(file.path)],
    subject: 'My Invite QR Code',
    text: text ??'Scan this QR code to join me on GoSpeed Hub!',
  );
}
