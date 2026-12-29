import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:video_compress/video_compress.dart';

/// Client-side media compression before uploading to Cloudinary / Cloud Storage.
/// Shrinks camera photos (~4–6 MB -> ~150–250 KB) and notice videos (~45 MB -> ~8–12 MB)
/// while gracefully falling back to original bytes on unsupported environments/tests.
class MediaCompressionService {
  MediaCompressionService._();

  static const int maxUploadBytes = 95 * 1024 * 1024; // 95 MB (Cloudinary 100 MB free cap)

  static Future<Uint8List> compressImageBytes(
    Uint8List input, {
    int maxWidth = 1280,
    int maxHeight = 1280,
    int quality = 76,
    bool isPng = false,
  }) async {
    if (input.length <= 90 * 1024) {
      return input; // Already lightweight
    }
    try {
      final result = await FlutterImageCompress.compressWithList(
        input,
        minWidth: maxWidth,
        minHeight: maxHeight,
        quality: quality,
        format: isPng ? CompressFormat.png : CompressFormat.jpeg,
      );
      if (result.isNotEmpty && result.length < input.length) {
        return result;
      }
    } catch (_) {
      // Safe fallback when native plugin channel isn't mounted (e.g. unit tests)
    }
    return input;
  }

  static Future<Uint8List> compressVideoFile(String filePath) async {
    Uint8List? bytes;
    try {
      final info = await VideoCompress.compressVideo(
        filePath,
        quality: VideoQuality.MediumQuality,
        deleteOrigin: false,
        includeAudio: true,
      );
      final compressedPath = info?.file?.path;
      if (compressedPath != null && compressedPath.isNotEmpty) {
        final f = File(compressedPath);
        if (await f.exists()) {
          bytes = await f.readAsBytes();
        }
      }
    } catch (_) {
      // Fallback to original file if hardware encoder fails or in unit tests
    } finally {
      try {
        await VideoCompress.deleteAllCache();
      } catch (_) {}
    }

    bytes ??= await File(filePath).readAsBytes();
    if (bytes.length > maxUploadBytes) {
      throw StateError(
        'Video is still larger than 95 MB after compression. Please trim or pick a shorter clip.',
      );
    }
    return bytes;
  }
}
