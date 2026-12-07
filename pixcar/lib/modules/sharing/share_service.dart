import 'dart:ui';

import 'package:share_plus/share_plus.dart';

import '../../core/logging/boot_logger.dart';

/// Cross-platform sharing service supporting native Android ShareSheet
/// and Windows Share contract via `share_plus`.
class ShareService {
  ShareService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;

  Future<ShareResult> shareText(
    String text, {
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    try {
      final result = await Share.share(
        text,
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      );
      _logger.log('ShareService', 'Shared text (${result.status.name})');
      return result;
    } catch (error, stackTrace) {
      _logger.error('ShareService', error, stackTrace);
      rethrow;
    }
  }

  Future<ShareResult> shareFiles(
    List<String> filePaths, {
    String? text,
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    try {
      final xFiles = filePaths.map((path) => XFile(path)).toList();
      final result = await Share.shareXFiles(
        xFiles,
        text: text,
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      );
      _logger.log(
        'ShareService',
        'Shared ${xFiles.length} file(s) (${result.status.name})',
      );
      return result;
    } catch (error, stackTrace) {
      _logger.error('ShareService', error, stackTrace);
      rethrow;
    }
  }
}
