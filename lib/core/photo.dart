import 'dart:typed_data';
import 'dart:math';

import 'package:image_picker/image_picker.dart';

class PhotoAttachment {
  PhotoAttachment(this.bytes, this.contentType) : id = _newId();

  final Uint8List bytes;
  final String contentType;
  final String id;

  static String _newId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static Future<PhotoAttachment> fromFile(XFile file) async {
    const maxBytes = 15 * 1024 * 1024;
    if (await file.length() > maxBytes) {
      throw const FormatException('A foto deve ter no máximo 15 MiB.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > maxBytes) {
      throw const FormatException('A foto deve ter no máximo 15 MiB.');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return PhotoAttachment(bytes, 'image/jpeg');
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= png.length &&
        List.generate(
          png.length,
          (i) => bytes[i],
        ).asMap().entries.every((e) => e.value == png[e.key])) {
      return PhotoAttachment(bytes, 'image/png');
    }
    throw const FormatException('Selecione uma foto JPEG ou PNG.');
  }
}
