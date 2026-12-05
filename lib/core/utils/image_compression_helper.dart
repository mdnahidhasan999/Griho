// noinspection SpellCheckingInspection
import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

enum GrihoImagePreset {
  /// Profile photo: ~50–100 KB, crisp for avatars & full-screen view
  avatar(
    maxSizeKb: 100,
    minWidth: 600,
    minHeight: 600,
    initialQuality: 78,
    minQuality: 55,
  ),

  /// NID & payment receipts: ~180–300 KB, text stays sharp when zoomed
  document(
    maxSizeKb: 300,
    minWidth: 1440,
    minHeight: 1440,
    initialQuality: 82,
    minQuality: 60,
  );

  const GrihoImagePreset({
    required this.maxSizeKb,
    required this.minWidth,
    required this.minHeight,
    required this.initialQuality,
    required this.minQuality,
  });

  final int maxSizeKb;
  final int minWidth;
  final int minHeight;
  final int initialQuality;
  final int minQuality;
}

class ImageCompressionHelper {
  ImageCompressionHelper._();

  static int _counter = 0;

  /// Preset-based compression (recommended for FirebaseStorageService).
  static Future<File?> compressWithPreset(
    File file, {
    GrihoImagePreset preset = GrihoImagePreset.avatar,
  }) {
    return compressImage(
      file,
      maxSizeKb: preset.maxSizeKb,
      initialQuality: preset.initialQuality,
      minQuality: preset.minQuality,
      minWidth: preset.minWidth,
      minHeight: preset.minHeight,
    );
  }

  /// Backward-compatible adaptive image compressor.
  /// Always compresses from the original file to avoid double-JPEG artifacts.
  static Future<File?> compressImage(
    File file, {
    int maxSizeKb = 100,
    int initialQuality = 78,
    int minQuality = 52,
    int minWidth = 720,
    int minHeight = 720,
  }) async {
    if (!await file.exists()) {
      return null;
    }

    File? bestFile;
    int? bestBytes;

    try {
      final dir = await getTemporaryDirectory();
      final maxBytes = maxSizeKb * 1024;

      var quality = initialQuality.clamp(minQuality, 95);
      var width = minWidth;
      var height = minHeight;

      // Up to 3 adaptive passes to reach target size while preserving sharpness.
      for (var attempt = 0; attempt < 3; attempt++) {
        final uniqueKey =
            '${DateTime.now().microsecondsSinceEpoch}_${++_counter}';
        final targetPath = '${dir.absolute.path}/griho_cmp_$uniqueKey.jpg';

        final xFile = await FlutterImageCompress.compressAndGetFile(
          file.absolute.path,
          targetPath,
          quality: quality,
          minWidth: width,
          minHeight: height,
          format: CompressFormat.jpeg,
          keepExif: false,
        );

        if (xFile == null) {
          break;
        }

        final candidate = File(xFile.path);
        final candidateBytes = await candidate.length();

        // Keep the smallest valid output and clean up the other temp file.
        if (bestFile == null ||
            bestBytes == null ||
            candidateBytes < bestBytes) {
          if (bestFile != null && await bestFile.exists()) {
            try {
              await bestFile.delete();
            } catch (_) {}
          }
          bestFile = candidate;
          bestBytes = candidateBytes;
        } else {
          try {
            await candidate.delete();
          } catch (_) {}
        }

        if (bestBytes <= maxBytes) {
          return bestFile;
        }

        // Step down gently for next pass while keeping text readable.
        quality = (quality - 12).clamp(minQuality, 95);
        width = (width * 0.85).round().clamp(480, minWidth);
        height = (height * 0.85).round().clamp(480, minHeight);
      }

      return bestFile;
    } catch (_) {
      if (bestFile != null && await bestFile.exists()) {
        try {
          await bestFile.delete();
        } catch (_) {}
      }
      return null;
    }
  }
}
