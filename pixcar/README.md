# pixcar

Modular cross-platform Flutter starter targeting **Windows** and **Android**.

## Project Layout

```text
pixcar/
├── pubspec.yaml
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml
│       └── kotlin/com/pixcar/app/MainActivity.kt
└── lib/
    ├── main.dart
    ├── app/
    │   └── pixcar_app.dart
    ├── core/
    │   ├── logging/boot_logger.dart
    │   ├── platform/platform_info.dart
    │   └── services/service_locator.dart
    ├── modules/
    │   ├── audio/audio_service.dart
    │   ├── connectivity/connectivity_service.dart
    │   ├── files/file_picker_service.dart
    │   ├── media/media_processor_service.dart
    │   ├── pdf/pdf_viewer_page.dart
    │   ├── printing/print_service.dart
    │   ├── sharing/share_service.dart
    │   ├── storage/disk_space_service.dart
    │   └── window/window_manager_service.dart
    └── ui/
        └── dashboard_page.dart
```

## Quick Start

```bash
flutter pub get
flutter run -d windows
flutter run -d android
```

Boot diagnostics are written synchronously and asynchronously to `native_boot.log` inside the application support directory (and next to the executable on Windows when writable).
