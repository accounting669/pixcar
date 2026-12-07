import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/logging/boot_logger.dart';
import '../core/platform/platform_info.dart';
import '../core/services/service_locator.dart';
import '../modules/audio/audio_service.dart';
import '../modules/connectivity/connectivity_service.dart';
import '../modules/media/media_processor_service.dart';
import '../modules/pdf/pdf_viewer_page.dart';
import '../modules/storage/disk_space_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final ServiceLocator _services = ServiceLocator.instance;

  DiskSpaceInfo? _diskInfo;
  ProcessedMediaResult? _lastMedia;
  String? _pickedFilePath;
  Uint8List? _generatedPdf;
  bool _alwaysOnTop = false;
  bool _busy = false;
  String _statusMessage = 'Ready';

  @override
  void initState() {
    super.initState();
    _refreshDiagnostics();
  }

  Future<void> _refreshDiagnostics() async {
    try {
      final disk = await _services.diskSpace.queryAppStorageSpace();
      await _services.connectivity.refresh();
      if (!mounted) return;
      setState(() {
        _diskInfo = disk;
      });
    } catch (error) {
      _setStatus('Diagnostic check failed: $error');
    }
  }

  void _setStatus(String message) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
    });
  }

  Future<void> _pickAndPlayAudio() async {
    final picked = await _services.files.pickAudioFile();
    if (picked == null) return;
    await _services.audio.playFile(picked.path);
    _setStatus('Playing ${picked.name}');
  }

  Future<void> _processSampleOrPickedImage() async {
    setState(() => _busy = true);
    try {
      final picked = await _services.files.pickImageFile();
      final sourcePath =
          picked?.path ?? await _services.media.generateSampleBitmap();
      final result = await _services.media.processImageFile(
        inputPath: sourcePath,
        maxWidth: 960,
        maxHeight: 960,
        format: MediaOutputFormat.jpeg,
      );
      if (!mounted) return;
      setState(() {
        _lastMedia = result;
        _pickedFilePath = result.outputPath;
      });
      _setStatus(
        'Processed ${result.width}x${result.height} in ${result.elapsed.inMilliseconds}ms',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buildAndOpenReportPdf() async {
    setState(() => _busy = true);
    try {
      final bytes = await _services.printing.buildDiagnosticReportPdf(
        appName: 'pixcar',
        platformSummary: PlatformInfo.summary,
        networkSummary: _services.connectivity.latest.label,
        diskSummary: _diskInfo?.formattedSummary ?? 'Unavailable',
        recentLogLines: _services.bootLogger.entries
            .map((e) => e.formatLine())
            .toList(),
      );
      if (!mounted) return;
      setState(() {
        _generatedPdf = bytes;
      });
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerPage(
            title: 'pixcar Diagnostic Report',
            bytes: bytes,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openPickedPdf() async {
    final picked = await _services.files.pickPdfFile();
    if (picked == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PdfViewerPage(
          title: picked.name,
          filePath: picked.path,
        ),
      ),
    );
  }

  Future<void> _printReport() async {
    final pdfBytes = _generatedPdf ??
        await _services.printing.buildDiagnosticReportPdf(
          appName: 'pixcar',
          platformSummary: PlatformInfo.summary,
          networkSummary: _services.connectivity.latest.label,
          diskSummary: _diskInfo?.formattedSummary ?? 'Unavailable',
          recentLogLines: _services.bootLogger.entries
              .map((e) => e.formatLine())
              .toList(),
        );
    await _services.printing.printPdfBytes(pdfBytes);
    _setStatus('Print job dialog closed');
  }

  Future<void> _shareDiagnosticBundle() async {
    final target = _pickedFilePath ?? _services.bootLogger.logFilePath;
    if (target != null) {
      await _services.sharing.shareFiles(
        <String>[target],
        subject: 'pixcar diagnostics',
        text: 'Shared from pixcar (${PlatformInfo.summary})',
      );
      _setStatus('Shared $target');
    } else {
      await _services.sharing.shareText('pixcar diagnostics: $_statusMessage');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      appBar: AppBar(
        title: const Text('pixcar'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh Diagnostics',
            onPressed: _refreshDiagnostics,
            icon: const Icon(Icons.refresh),
          ),
          if (_services.windowManager.isSupported) ...<Widget>[
            IconButton(
              tooltip: 'Toggle Always on Top',
              onPressed: () async {
                setState(() => _alwaysOnTop = !_alwaysOnTop);
                await _services.windowManager.toggleAlwaysOnTop(_alwaysOnTop);
              },
              icon: Icon(
                _alwaysOnTop ? Icons.push_pin : Icons.push_pin_outlined,
              ),
            ),
            IconButton(
              tooltip: 'Maximize / Restore Window',
              onPressed: _services.windowManager.toggleMaximize,
              icon: const Icon(Icons.crop_square),
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDiagnostics,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: <Widget>[
            Text(
              '${PlatformInfo.summary} · $_statusMessage',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade700,
                  ),
            ),
            if (_busy) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: isWide ? 2 : 1,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: isWide ? 2.1 : 1.7,
              children: <Widget>[
                _buildConnectivityAndStorageCard(),
                _buildAudioCard(),
                _buildMediaCard(),
                _buildDocumentsAndShareCard(),
              ],
            ),
            const SizedBox(height: 16),
            _buildBootLogCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectivityAndStorageCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Network & Disk Space',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            StreamBuilder<NetworkStatusSnapshot>(
              stream: _services.connectivity.stream,
              initialData: _services.connectivity.latest,
              builder: (context, snapshot) {
                final data = snapshot.data;
                return Text('Network: ${data?.label ?? 'Checking...'}');
              },
            ),
            const SizedBox(height: 6),
            Text(
              'Storage: ${_diskInfo?.formattedSummary ?? 'Probing...'}',
            ),
            const Spacer(),
            FilledButton.tonal(
              onPressed: _refreshDiagnostics,
              child: const Text('Re-check System'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAudioCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StreamBuilder<AudioPlaybackSnapshot>(
          stream: _services.audio.snapshots,
          initialData: _services.audio.current,
          builder: (context, snapshot) {
            final audio = snapshot.data ?? _services.audio.current;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Audio Playback',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(audio.sourceLabel ?? 'No track selected'),
                const SizedBox(height: 4),
                Text(
                  '${audio.position.inSeconds}s / ${audio.duration.inSeconds}s '
                  '(${audio.state.name})',
                ),
                const Spacer(),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    FilledButton.tonal(
                      onPressed: _pickAndPlayAudio,
                      child: const Text('Pick Audio'),
                    ),
                    IconButton(
                      onPressed: audio.isPlaying
                          ? _services.audio.pause
                          : _services.audio.resume,
                      icon: Icon(
                        audio.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                    IconButton(
                      onPressed: _services.audio.stop,
                      icon: const Icon(Icons.stop),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildMediaCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Media Processing',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              _lastMedia == null
                  ? 'Resize, re-encode, and SHA-256 hash images in a background isolate.'
                  : 'Output: ${_lastMedia!.width}x${_lastMedia!.height} '
                      '(${_lastMedia!.byteLength} bytes)',
            ),
            const Spacer(),
            FilledButton.tonal(
              onPressed: _processSampleOrPickedImage,
              child: const Text('Pick / Process Image'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentsAndShareCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'PDF, Print & Share',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Generate diagnostic PDFs, view local PDFs, print, or share logs.',
            ),
            const Spacer(),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonal(
                  onPressed: _buildAndOpenReportPdf,
                  child: const Text('Report PDF'),
                ),
                OutlinedButton(
                  onPressed: _openPickedPdf,
                  child: const Text('Open PDF'),
                ),
                OutlinedButton(
                  onPressed: _printReport,
                  child: const Text('Print'),
                ),
                OutlinedButton(
                  onPressed: _shareDiagnosticBundle,
                  child: const Text('Share'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBootLogCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'native_boot.log',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: () async {
                    await _services.bootLogger.clearLog();
                    if (mounted) setState(() {});
                  },
                  child: const Text('Clear Log'),
                ),
              ],
            ),
            if (_services.bootLogger.logFilePath != null)
              Text(
                _services.bootLogger.logFilePath!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            StreamBuilder<BootLogEntry>(
              stream: _services.bootLogger.stream,
              builder: (context, _) {
                final lines = _services.bootLogger.entries
                    .reversed
                    .take(12)
                    .map((e) => e.formatLine())
                    .join('\n');
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    lines.isEmpty ? 'No log entries recorded yet.' : lines,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
