import 'dart:ui';

import 'package:window_manager/window_manager.dart';

import '../../core/logging/boot_logger.dart';
import '../../core/platform/platform_info.dart';

/// Manages desktop window bounds, minimum dimensions, and lifecycle on Windows.
/// Safely no-ops on Android.
class WindowManagerService with WindowListener {
  WindowManagerService({required BootLogger logger}) : _logger = logger;

  final BootLogger _logger;
  bool _initialized = false;

  bool get isSupported => PlatformInfo.isWindows;

  Future<void> initialize() async {
    if (!isSupported || _initialized) return;

    await windowManager.ensureInitialized();
    windowManager.addListener(this);

    const WindowOptions windowOptions = WindowOptions(
      size: Size(1280, 820),
      minimumSize: Size(920, 620),
      center: true,
      title: 'pixcar',
      titleBarStyle: TitleBarStyle.normal,
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });

    _initialized = true;
    _logger.log('WindowManager', 'Windows desktop frame initialized (1280x820)');
  }

  Future<void> toggleMaximize() async {
    if (!isSupported) return;
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  Future<void> toggleAlwaysOnTop(bool enabled) async {
    if (!isSupported) return;
    await windowManager.setAlwaysOnTop(enabled);
    _logger.log('WindowManager', 'AlwaysOnTop set to $enabled');
  }

  Future<void> setFullScreen(bool enabled) async {
    if (!isSupported) return;
    await windowManager.setFullScreen(enabled);
    _logger.log('WindowManager', 'FullScreen set to $enabled');
  }

  Future<void> centerWindow() async {
    if (!isSupported) return;
    await windowManager.center();
  }

  @override
  void onWindowMaximize() {
    _logger.log('WindowManager', 'Window maximized');
  }

  @override
  void onWindowUnmaximize() {
    _logger.log('WindowManager', 'Window restored');
  }

  @override
  void onWindowClose() {
    _logger.log('WindowManager', 'Window close requested');
  }

  Future<void> dispose() async {
    if (!isSupported || !_initialized) return;
    windowManager.removeListener(this);
  }
}
