import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/logging/boot_logger.dart';

enum MediaOutputFormat { jpeg, png, webp }

class ProcessedMediaResult {
  const ProcessedMediaResult({
    required this.outputPath,
    required this.width,
    required this.height,
    required this.byteLength,
    required this.sha256Digest,
    required this.elapsed,
  });

  final String outputPath;
  final int width;
  final int height;
  final int byteLength;
  final String sha256Digest;
  final Duration elapsed;
}

class _ImageTransformJob {
  const _ImageTransformJob({
    required this.sourceBytes,
    required this.maxWidth,
    required this.maxHeight,
    required this.quality,
    required this.grayscale,
    required this.format,
  });

  final Uint8List sourceBytes;
  final int maxWidth;
  final int maxHeight;
  final int quality;
  final bool grayscale;
  final MediaOutputFormat format;
}

class _ImageTransformOutput {
  const _ImageTransformOutput({
    required this.encodedBytes,
    required this.width,
    required this.height,
    required this.sha256Digest,
  });

  final Uint8List encodedBytes;
  final int width;
  final int height;
  final String sha256Digest;
}

/// Cross-platform media processing pipeline executing CPU-heavy decoding,
/// resizing, filtering, and hashing inside background Dart isolates so UI
/// frames stay smooth on both Windows and Android.
class MediaProcessorService {
  MediaProcessorService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;

  Future<ProcessedMediaResult> processImageFile({
    required String inputPath,
    int maxWidth = 1280,
    int maxHeight = 1280,
    int quality = 85,
    bool grayscale = false,
    MediaOutputFormat format = MediaOutputFormat.jpeg,
  }) async {
    final stopwatch = Stopwatch()..start();
    final sourceFile = File(inputPath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Source media file not found', inputPath);
    }

    final Uint8List sourceBytes = await sourceFile.readAsBytes();
    final job = _ImageTransformJob(
      sourceBytes: sourceBytes,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      quality: quality,
      grayscale: grayscale,
      format: format,
    );

    final _ImageTransformOutput output =
        await Isolate.run(() => _runImageTransform(job));

    final tempDir = await getTemporaryDirectory();
    final outDir = Directory(p.join(tempDir.path, 'pixcar_media'));
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final ext = switch (format) {
      MediaOutputFormat.jpeg => 'jpg',
      MediaOutputFormat.png => 'png',
      MediaOutputFormat.webp => 'webp',
    };

    final baseName = p.basenameWithoutExtension(inputPath);
    final outPath = p.join(
      outDir.path,
      '${baseName}_${output.width}x${output.height}.$ext',
    );
    await File(outPath).writeAsBytes(output.encodedBytes, flush: true);

    stopwatch.stop();
    _logger.log(
      'MediaProcessor',
      'Processed $baseName -> ${output.width}x${output.height} ($ext, '
          '${output.encodedBytes.length} bytes) in ${stopwatch.elapsedMilliseconds}ms',
    );

    return ProcessedMediaResult(
      outputPath: outPath,
      width: output.width,
      height: output.height,
      byteLength: output.encodedBytes.length,
      sha256Digest: output.sha256Digest,
      elapsed: stopwatch.elapsed,
    );
  }

  /// Generates a lightweight synthetic sample PNG in the temp directory for
  /// smoke-testing the media, PDF, printing, and sharing modules without external assets.
  Future<String> generateSampleBitmap({
    int width = 640,
    int height = 360,
  }) async {
    final bytes = await Isolate.run(() {
      final canvas = img.Image(width: width, height: height);
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final r = (24 + (x / width) * 32).round();
          final g = (90 + (y / height) * 85).round();
          final b = (160 + ((x + y) / (width + height)) * 75).round();
          canvas.setPixelRgba(x, y, r, g, b, 255);
        }
      }
      return Uint8List.fromList(img.encodePng(canvas));
    });

    final tempDir = await getTemporaryDirectory();
    final file = File(p.join(tempDir.path, 'pixcar_sample.png'));
    await file.writeAsBytes(bytes, flush: true);
    _logger.log('MediaProcessor', 'Generated sample bitmap at ${file.path}');
    return file.path;
  }

  static _ImageTransformOutput _runImageTransform(_ImageTransformJob job) {
    final decoded = img.decodeImage(job.sourceBytes);
    if (decoded == null) {
      throw const FormatException('Unsupported or corrupt image payload');
    }

    img.Image working = img.bakeOrientation(decoded);

    if (working.width > job.maxWidth || working.height > job.maxHeight) {
      working = img.copyResize(
        working,
        width: working.width >= working.height ? job.maxWidth : null,
        height: working.height > working.width ? job.maxHeight : null,
        interpolation: img.Interpolation.cubic,
      );
    }

    if (job.grayscale) {
      working = img.grayscale(working);
    }

    final List<int> encoded = switch (job.format) {
      MediaOutputFormat.jpeg => img.encodeJpg(working, quality: job.quality),
      MediaOutputFormat.png => img.encodePng(working),
      MediaOutputFormat.webp => img.encodePng(working), // fallback-safe lossless
    };

    final bytes = Uint8List.fromList(encoded);
    final digest = sha256.convert(bytes).toString();

    return _ImageTransformOutput(
      encodedBytes: bytes,
      width: working.width,
      height: working.height,
      sha256Digest: digest,
    );
  }
}
