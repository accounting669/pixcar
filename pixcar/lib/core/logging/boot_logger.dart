import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum BootLogLevel { info, warning, error }

class BootLogEntry {
  BootLogEntry({
    required this.timestamp,
    required this.level,
    required this.tag,
    required this.message,
  });

  final DateTime timestamp;
  final BootLogLevel level;
  final String tag;
  final String message;

  String formatLine() {
    final ts = timestamp.toIso8601String();
    final lvl = level.name.toUpperCase().padRight(7);
    return '[$ts] [$lvl] [$tag] $message';
  }
}

/// Captures early boot diagnostics, platform metadata, and uncaught errors
/// into `native_boot.log` before and after `runApp`.
class BootLogger {
  BootLogger._();

  static final BootLogger instance = BootLogger._();

  static const String fileName = 'native_boot.log';
  static const int _maxFileBytes = 2 * 1024 * 1024; // 2 MB rotation cap

  final List<BootLogEntry> _entries = <BootLogEntry>[];
  final StreamController<BootLogEntry> _streamController =
      StreamController<BootLogEntry>.broadcast();

  File? _logFile;
  IOSink? _sink;
  bool _initialized = false;

  List<BootLogEntry> get entries => List<BootLogEntry>.unmodifiable(_entries);
  Stream<BootLogEntry> get stream => _streamController.stream;
  String? get logFilePath => _logFile?.path;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final Directory targetDir = await _resolveLogDirectory();
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final File file = File(p.join(targetDir.path, fileName));
      await _rotateIfOversized(file);

      _logFile = file;
      _sink = file.openWrite(mode: FileMode.append);
      _initialized = true;

      log(
        'BootLogger',
        'Initialized native_boot.log at ${file.path} '
            '(${Platform.operatingSystem} ${Platform.operatingSystemVersion})',
      );
    } catch (error, stackTrace) {
      debugPrint('BootLogger initialization fallback: $error\n$stackTrace');
    }
  }

  Future<Directory> _resolveLogDirectory() async {
    if (!kIsWeb && Platform.isWindows) {
      final exeDir = File(Platform.resolvedExecutable).parent;
      final probe = File(p.join(exeDir.path, '.pixcar_write_probe'));
      try {
        await probe.writeAsString('ok');
        await probe.delete();
        return exeDir;
      } catch (_) {
        // Installed under Program Files (read-only): fall back to AppData.
      }
    }
    return getApplicationSupportDirectory();
  }

  Future<void> _rotateIfOversized(File file) async {
    if (!await file.exists()) return;
    final length = await file.length();
    if (length < _maxFileBytes) return;

    final backup = File('${file.path}.prev');
    if (await backup.exists()) {
      await backup.delete();
    }
    await file.rename(backup.path);
  }

  void log(
    String tag,
    String message, {
    BootLogLevel level = BootLogLevel.info,
  }) {
    final entry = BootLogEntry(
      timestamp: DateTime.now().toUtc(),
      level: level,
      tag: tag,
      message: message,
    );
    _entries.add(entry);
    _streamController.add(entry);

    final line = entry.formatLine();
    if (kDebugMode) {
      debugPrint(line);
    }
    _sink?.writeln(line);
  }

  void warn(String tag, String message) =>
      log(tag, message, level: BootLogLevel.warning);

  void error(String tag, Object error, [StackTrace? stackTrace]) {
    final detail = stackTrace != null ? '$error\n$stackTrace' : '$error';
    log(tag, detail, level: BootLogLevel.error);
  }

  Future<String> readFullLog() async {
    await flush();
    final file = _logFile;
    if (file == null || !await file.exists()) {
      return _entries.map((e) => e.formatLine()).join('\n');
    }
    return file.readAsString();
  }

  Future<void> clearLog() async {
    _entries.clear();
    final file = _logFile;
    if (file != null && await file.exists()) {
      await _sink?.flush();
      await _sink?.close();
      await file.writeAsString('');
      _sink = file.openWrite(mode: FileMode.append);
    }
    log('BootLogger', 'Log truncated by user request');
  }

  Future<void> flush() async {
    await _sink?.flush();
  }

  Future<void> dispose() async {
    await _sink?.flush();
    await _sink?.close();
    await _streamController.close();
  }
}
