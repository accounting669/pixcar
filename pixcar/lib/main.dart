import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'app/pixcar_app.dart';
import 'core/logging/boot_logger.dart';
import 'core/services/service_locator.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      final bootLogger = BootLogger.instance;
      await bootLogger.initialize();

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        bootLogger.error(
          'FlutterError',
          details.exception,
          details.stack,
        );
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        bootLogger.error('PlatformDispatcher', error, stack);
        return true;
      };

      await ServiceLocator.instance.initializeAll();
      runApp(const PixcarApp());
    },
    (Object error, StackTrace stack) {
      BootLogger.instance.error('ZoneUncaught', error, stack);
    },
  );
}
