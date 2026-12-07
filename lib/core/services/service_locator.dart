import '../../modules/audio/audio_service.dart';
import '../../modules/connectivity/connectivity_service.dart';
import '../../modules/files/file_picker_service.dart';
import '../../modules/media/media_processor_service.dart';
import '../../modules/printing/print_service.dart';
import '../../modules/sharing/share_service.dart';
import '../../modules/storage/disk_space_service.dart';
import '../../modules/window/window_manager_service.dart';
import '../logging/boot_logger.dart';

/// Lightweight service registry managing initialization and clean shutdown
/// across all pixcar feature modules.
class ServiceLocator {
  ServiceLocator._();

  static final ServiceLocator instance = ServiceLocator._();

  late final BootLogger bootLogger = BootLogger.instance;
  late final AudioService audio = AudioService(logger: bootLogger);
  late final MediaProcessorService media =
      MediaProcessorService(logger: bootLogger);
  late final FilePickerService files = FilePickerService(logger: bootLogger);
  late final PrintService printing = PrintService(logger: bootLogger);
  late final ShareService sharing = ShareService(logger: bootLogger);
  late final ConnectivityService connectivity =
      ConnectivityService(logger: bootLogger);
  late final DiskSpaceService diskSpace = DiskSpaceService(logger: bootLogger);
  late final WindowManagerService windowManager =
      WindowManagerService(logger: bootLogger);

  bool _initialized = false;

  Future<void> initializeAll() async {
    if (_initialized) return;

    await bootLogger.initialize();
    bootLogger.log('ServiceLocator', 'Starting module initialization');

    await Future.wait<void>(<Future<void>>[
      audio.initialize(),
      connectivity.initialize(),
      windowManager.initialize(),
    ]);

    _initialized = true;
    bootLogger.log('ServiceLocator', 'All core services initialized');
    await bootLogger.flush();
  }

  Future<void> disposeAll() async {
    await audio.dispose();
    await connectivity.dispose();
    await windowManager.dispose();
    await bootLogger.dispose();
  }
}
