import 'dart:io';

import 'package:flutter/foundation.dart';

/// Safe platform detection helper that isolates `dart:io` checks.
class PlatformInfo {
  const PlatformInfo._();

  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  static String get summary {
    if (kIsWeb) return 'Web';
    return '${Platform.operatingSystem} (${Platform.numberOfProcessors} cores)';
  }
}
