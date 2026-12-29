import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:video_compress/video_compress.dart';

/// Fast client-side media compressor before uploading to Cloudinary / Storage.
class MediaCompressionService {
  MediaCompressionService._();

  static const int maxUploadBytes = 95 * 1024 * 1024;
  static const int fastPassVideoBytes = 12 * 1024 * 1024; // <= 12 MB skips slow re-encode

  static Future<Uint8List> compressImageBytes(
    Uint8List input, {
    int maxWidth = 1280,
    int maxHeight = 1280,
    int quality = 76,
    bool isPng = false,
  }) async {
    if (input.length <= 90 * 1024) {
      return input;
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
    } catch (_) {}
    return input;
  }

  static Future<Uint8List> compressVideoFile(String filePath) async {
    final original = File(filePath);
    if (await original.exists()) {
      final rawLen = await original.length();
      // Short/already-compact videos upload immediately without a 45s phone re-encode
      if (rawLen <= fastPassVideoBytes) {
        return original.readAsBytes();
      }
    }

    Uint8List? bytes;
    try {
      final info = await VideoCompress.compressVideo(
        filePath,
        quality: VideoQuality.Res640x480Quality,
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
    } catch (_) {} finally {
      try {
        await VideoCompress.deleteAllCache();
      } catch (_) {}
    }

    bytes ??= await original.readAsBytes();
    if (bytes.length > maxUploadBytes) {
      throw StateError(
        'Video is larger than 95 MB even after compression. Please pick a shorter clip.',
      );
    }
    return bytes;
  }
}
