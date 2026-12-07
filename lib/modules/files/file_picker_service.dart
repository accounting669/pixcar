import 'package:file_picker/file_picker.dart';

import '../../core/logging/boot_logger.dart';

class PickedFileInfo {
  const PickedFileInfo({
    required this.name,
    required this.path,
    required this.sizeBytes,
    this.extension,
  });

  final String name;
  final String path;
  final int sizeBytes;
  final String? extension;
}

/// Cross-platform file and directory picker wrapping `file_picker`
/// (Android SAF + Windows native Win32 dialogs).
class FilePickerService {
  FilePickerService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;

  Future<PickedFileInfo?> pickSingleFile({
    List<String>? allowedExtensions,
    String? dialogTitle,
  }) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        dialogTitle: dialogTitle,
        type: allowedExtensions == null ? FileType.any : FileType.custom,
        allowedExtensions: allowedExtensions,
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      final file = result.files.single;
      if (file.path == null) {
        return null;
      }

      final info = PickedFileInfo(
        name: file.name,
        path: file.path!,
        sizeBytes: file.size,
        extension: file.extension,
      );
      _logger.log('FilePicker', 'Picked file: ${info.name} (${info.sizeBytes} bytes)');
      return info;
    } catch (error, stackTrace) {
      _logger.error('FilePicker', error, stackTrace);
      rethrow;
    }
  }

  Future<PickedFileInfo?> pickAudioFile() => pickSingleFile(
        dialogTitle: 'Select Audio Track',
        allowedExtensions: <String>['mp3', 'wav', 'aac', 'm4a', 'ogg', 'flac'],
      );

  Future<PickedFileInfo?> pickImageFile() => pickSingleFile(
        dialogTitle: 'Select Image for Processing',
        allowedExtensions: <String>['png', 'jpg', 'jpeg', 'webp', 'bmp'],
      );

  Future<PickedFileInfo?> pickPdfFile() => pickSingleFile(
        dialogTitle: 'Select PDF Document',
        allowedExtensions: <String>['pdf'],
      );

  Future<String?> pickDirectory({String? dialogTitle}) async {
    try {
      final dirPath = await FilePicker.platform.getDirectoryPath(
        dialogTitle: dialogTitle,
      );
      if (dirPath != null) {
        _logger.log('FilePicker', 'Picked directory: $dirPath');
      }
      return dirPath;
    } catch (error, stackTrace) {
      _logger.error('FilePicker', error, stackTrace);
      rethrow;
    }
  }
}
