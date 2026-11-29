import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// File helpers for scan images and exported report cards.
class ImageService {
  ImageService._();

  static const int maxUploadBytes = 10 * 1024 * 1024;

  /// Detects the image type from magic bytes ("jpeg", "png", "webp", "gif", "bmp").
  static String detectSubtype(Uint8List bytes) {
    if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return 'jpeg';
    if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
      return 'png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    if (bytes.length >= 3 && bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) return 'gif';
    if (bytes.length >= 2 && bytes[0] == 0x42 && bytes[1] == 0x4D) return 'bmp';
    return 'jpeg';
  }

  static String extensionFor(String subtype) => subtype == 'jpeg' ? 'jpg' : subtype;

  /// Removes EXIF/XMP (APP1), IPTC (APP13), APP12 and comment segments from a
  /// JPEG so GPS location / device info is never uploaded. Pixel data, JFIF,
  /// ICC colour profile and Adobe segments are kept. Non-JPEG or unusual
  /// files are returned unchanged.
  static Uint8List stripJpegMetadata(Uint8List bytes) {
    try {
      if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return bytes;
      final out = BytesBuilder(copy: false);
      out.add(const [0xFF, 0xD8]);
      var i = 2;
      while (i < bytes.length) {
        if (bytes[i] != 0xFF) return bytes;
        while (i < bytes.length && bytes[i] == 0xFF) {
          i++;
        }
        if (i >= bytes.length) return bytes;
        final marker = bytes[i];
        i++;

        if (marker == 0xDA) {
          // Start of scan: copy marker + everything after it unchanged.
          out.add(const [0xFF, 0xDA]);
          out.add(Uint8List.sublistView(bytes, i));
          return out.toBytes();
        }
        if (marker == 0xD9) {
          out.add(const [0xFF, 0xD9]);
          return out.toBytes();
        }
        if ((marker >= 0xD0 && marker <= 0xD7) || marker == 0x01) {
          out.add([0xFF, marker]);
          continue;
        }
        if (i + 1 >= bytes.length) return bytes;
        final length = (bytes[i] << 8) | bytes[i + 1];
        if (length < 2 || i + length > bytes.length) return bytes;

        final isMetadata = marker == 0xE1 || marker == 0xEC || marker == 0xED || marker == 0xFE;
        if (!isMetadata) {
          out.add([0xFF, marker]);
          out.add(Uint8List.sublistView(bytes, i, i + length));
        }
        i += length;
      }
      return bytes;
    } catch (e) {
      debugPrint('stripJpegMetadata failed, sending original bytes: $e');
      return bytes;
    }
  }

  static Future<Directory> _subDir(String name) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, name));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies a picked/captured image into app-private storage so history
  /// thumbnails survive cache clean-ups. Returns the new path.
  static Future<String> persistScanImage(String sourcePath) async {
    final src = File(sourcePath);
    if (!await src.exists()) throw const FileSystemException('Source image not found');
    final dir = await _subDir('scans');
    var ext = p.extension(sourcePath).toLowerCase();
    if (ext.isEmpty || ext.length > 5) ext = '.jpg';
    final dest = p.join(dir.path, 'scan_${DateTime.now().millisecondsSinceEpoch}$ext');
    final copied = await src.copy(dest);
    return copied.path;
  }

  /// Writes bytes (e.g. a rendered demo sample) to a temporary file.
  static Future<String> writeTempBytes(Uint8List bytes, String fileName) async {
    final tmp = await getTemporaryDirectory();
    final file = File(p.join(tmp.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Saves a plain-text dermatologist hand-off card. Returns the file path.
  static Future<String> saveReportText(String text) async {
    final dir = await _subDir('reports');
    final file = File(p.join(dir.path, 'skin_report_${DateTime.now().millisecondsSinceEpoch}.txt'));
    await file.writeAsString(text, flush: true);
    return file.path;
  }

  static Future<void> deleteQuietly(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('Could not delete $path: $e');
    }
  }

  static Future<void> deleteAllScanImages() async {
    try {
      final dir = await _subDir('scans');
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    } catch (e) {
      debugPrint('Could not clear scan images: $e');
    }
  }
}
