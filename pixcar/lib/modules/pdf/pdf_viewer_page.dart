import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/logging/boot_logger.dart';

/// Cross-platform PDF viewer screen using PDFium via `pdfrx`
/// (native acceleration on both Windows and Android).
class PdfViewerPage extends StatefulWidget {
  const PdfViewerPage({
    super.key,
    required this.title,
    this.filePath,
    this.bytes,
    this.assetPath,
  }) : assert(
          filePath != null || bytes != null || assetPath != null,
          'Provide filePath, bytes, or assetPath to PdfViewerPage.',
        );

  final String title;
  final String? filePath;
  final Uint8List? bytes;
  final String? assetPath;

  @override
  State<PdfViewerPage> createState() => _PdfViewerPageState();
}

class _PdfViewerPageState extends State<PdfViewerPage> {
  final PdfViewerController _controller = PdfViewerController();
  int _currentPage = 1;
  int _pageCount = 0;

  @override
  void initState() {
    super.initState();
    BootLogger.instance.log(
      'PdfViewerPage',
      'Opening PDF "${widget.title}" '
          '(${widget.filePath ?? widget.assetPath ?? 'in-memory bytes'})',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          if (_pageCount > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '$_currentPage / $_pageCount',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Zoom Out',
            icon: const Icon(Icons.zoom_out),
            onPressed: () => _controller.zoomDown(),
          ),
          IconButton(
            tooltip: 'Zoom In',
            icon: const Icon(Icons.zoom_in),
            onPressed: () => _controller.zoomUp(),
          ),
        ],
      ),
      body: _buildViewer(),
    );
  }

  Widget _buildViewer() {
    final params = PdfViewerParams(
      onPageChanged: (pageNumber) {
        if (!mounted || pageNumber == null) return;
        setState(() {
          _currentPage = pageNumber;
        });
      },
      onDocumentChanged: (document) {
        if (!mounted) return;
        setState(() {
          _pageCount = document?.pages.length ?? 0;
        });
      },
    );

    if (widget.filePath != null) {
      return PdfViewer.file(
        widget.filePath!,
        controller: _controller,
        params: params,
      );
    }
    if (widget.bytes != null) {
      return PdfViewer.data(
        widget.bytes!,
        sourceName: widget.title,
        controller: _controller,
        params: params,
      );
    }
    return PdfViewer.asset(
      widget.assetPath!,
      controller: _controller,
      params: params,
    );
  }
}
