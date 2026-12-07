import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/logging/boot_logger.dart';
import '../../core/platform/platform_info.dart';

class DiskSpaceInfo {
  const DiskSpaceInfo({
    required this.mountPath,
    required this.freeBytes,
    required this.totalBytes,
  });

  final String mountPath;
  final int freeBytes;
  final int totalBytes;

  int get usedBytes => (totalBytes - freeBytes).clamp(0, totalBytes);
  double get freeGigabytes => freeBytes / (1024 * 1024 * 1024);
  double get totalGigabytes => totalBytes / (1024 * 1024 * 1024);
  double get usedFraction => totalBytes == 0 ? 0.0 : usedBytes / totalBytes;

  String get formattedSummary =>
      '${freeGigabytes.toStringAsFixed(2)} GB free / '
      '${totalGigabytes.toStringAsFixed(2)} GB total ($mountPath)';
}

typedef _GetDiskFreeSpaceExWNative = Int32 Function(
  Pointer<Utf16> lpDirectoryName,
  Pointer<Uint64> lpFreeBytesAvailableToCaller,
  Pointer<Uint64> lpTotalNumberOfBytes,
  Pointer<Uint64> lpTotalNumberOfFreeBytes,
);

typedef _GetDiskFreeSpaceExWDart = int Function(
  Pointer<Utf16> lpDirectoryName,
  Pointer<Uint64> lpFreeBytesAvailableToCaller,
  Pointer<Uint64> lpTotalNumberOfBytes,
  Pointer<Uint64> lpTotalNumberOfFreeBytes,
);

/// Cross-platform disk space service:
/// - Windows: queries Win32 `kernel32.dll` `GetDiskFreeSpaceExW` directly via `dart:ffi`.
/// - Android: invokes `MethodChannel('com.pixcar.app/storage')` backed by `android.os.StatFs`.
class DiskSpaceService {
  DiskSpaceService({required BootLogger logger}) : _logger = logger;

  static const MethodChannel _androidChannel =
      MethodChannel('com.pixcar.app/storage');

  final BootLogger _logger;

  Future<DiskSpaceInfo> queryAppStorageSpace() async {
    final appDir = await getApplicationDocumentsDirectory();

    if (PlatformInfo.isWindows) {
      return _queryWindowsDiskSpace(appDir.path);
    }
    if (PlatformInfo.isAndroid) {
      return _queryAndroidDiskSpace(appDir.path);
    }

    _logger.warn('DiskSpace', 'Unsupported platform for disk probe');
    return DiskSpaceInfo(mountPath: appDir.path, freeBytes: 0, totalBytes: 0);
  }

  DiskSpaceInfo _queryWindowsDiskSpace(String targetPath) {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final getDiskFreeSpaceExW = kernel32.lookupFunction<
        _GetDiskFreeSpaceExWNative,
        _GetDiskFreeSpaceExWDart>('GetDiskFreeSpaceExW');

    final pathPtr = targetPath.toNativeUtf16();
    final availablePtr = calloc<Uint64>();
    final totalPtr = calloc<Uint64>();
    final freePtr = calloc<Uint64>();

    try {
      final int ok = getDiskFreeSpaceExW(
        pathPtr,
        availablePtr,
        totalPtr,
        freePtr,
      );
      if (ok == 0) {
        throw OSError('GetDiskFreeSpaceExW failed for $targetPath');
      }
      final info = DiskSpaceInfo(
        mountPath: targetPath,
        freeBytes: availablePtr.value,
        totalBytes: totalPtr.value,
      );
      _logger.log('DiskSpace', info.formattedSummary);
      return info;
    } finally {
      calloc.free(pathPtr);
      calloc.free(availablePtr);
      calloc.free(totalPtr);
      calloc.free(freePtr);
    }
  }

  Future<DiskSpaceInfo> _queryAndroidDiskSpace(String targetPath) async {
    try {
      final Map<dynamic, dynamic>? result = await _androidChannel
          .invokeMapMethod<dynamic, dynamic>('getDiskSpace', <String, String>{
        'path': targetPath,
      });

      final int freeBytes = (result?['freeBytes'] as num?)?.toInt() ?? 0;
      final int totalBytes = (result?['totalBytes'] as num?)?.toInt() ?? 0;
      final info = DiskSpaceInfo(
        mountPath: targetPath,
        freeBytes: freeBytes,
        totalBytes: totalBytes,
      );
      _logger.log('DiskSpace', info.formattedSummary);
      return info;
    } on PlatformException catch (error, stackTrace) {
      _logger.error('DiskSpace', error, stackTrace);
      rethrow;
    }
  }

  Future<bool> hasMinimumFreeSpace(int requiredBytes) async {
    final info = await queryAppStorageSpace();
    return info.freeBytes >= requiredBytes;
  }
}
