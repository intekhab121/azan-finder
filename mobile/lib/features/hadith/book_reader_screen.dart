import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';

/// Horizontal left/right swipe PDF book reader powered by native Android PdfRenderer.
/// Caches downloaded PDFs locally so pages remain readable offline after first load.
class BookReaderScreen extends StatefulWidget {
  final HadithBook book;

  const BookReaderScreen({super.key, required this.book});

  static final RegExp _driveFileRegex = RegExp(
    r'https?://drive\.google\.com/(?:file/d/|open\?id=)([a-zA-Z0-9_-]+)',
  );

  static String normalizeBookUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    final driveMatch = _driveFileRegex.firstMatch(trimmed);
    if (driveMatch != null) {
      final fileId = driveMatch.group(1)!;
      return 'https://drive.google.com/uc?export=download&confirm=t&id=$fileId';
    }
    if (trimmed.contains('dropbox.com') && trimmed.contains('dl=0')) {
      return trimmed.replaceFirst('dl=0', 'dl=1');
    }
    return trimmed;
  }

  static bool isPageTemplateUrl(String url) =>
      url.contains('{001}') || url.contains('{page}');

  static String resolvePageImageUrl(String template, int oneBasedPage) {
    if (template.contains('{001}')) {
      return template.replaceAll(
        '{001}',
        oneBasedPage.toString().padLeft(3, '0'),
      );
    }
    return template.replaceAll('{page}', '$oneBasedPage');
  }

  @override
  State<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends State<BookReaderScreen> {
  static const _pdfChannel = MethodChannel('com.smartmasjid/pdf_renderer');

  late final PageController _pageCtrl;
  File? _localPdf;
  bool _isPageTemplateMode = false;
  int _totalPages = 0;
  int _currentPage = 1;
  bool _loadingPdf = true;
  double? _downloadProgress;
  String _downloadStatus = 'Preparing book...';
  bool _showOverlay = true;
  double _zoomScale = 1.0;
  String? _error;

  void _setZoom(double next) {
    setState(() => _zoomScale = next.clamp(1.0, 3.5));
  }

  @override
  void initState() {
    super.initState();
    _initBook();
  }

  @override
  void dispose() {
    if (_localPdf != null || _isPageTemplateMode) _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _downloadWithResume(String url, File destFile) async {
    final partFile = File('${destFile.path}.part');
    for (var attempt = 0; attempt < 2; attempt++) {
      final existingBytes =
          await partFile.exists() ? await partFile.length() : 0;
      final client = http.Client();
      IOSink? sink;
      try {
        final request = http.Request('GET', Uri.parse(url));
        if (existingBytes > 0) {
          request.headers['Range'] = 'bytes=$existingBytes-';
        }
        final response =
            await client.send(request).timeout(const Duration(seconds: 45));

        if (response.statusCode == 416 && existingBytes > 0) {
          await partFile.delete();
          continue;
        }
        if (response.statusCode != 200 && response.statusCode != 206) {
          throw StateError(
            'Unable to download book PDF (HTTP ${response.statusCode}).',
          );
        }

        final isPartial = response.statusCode == 206 && existingBytes > 0;
        var received = isPartial ? existingBytes : 0;
        int totalBytes = 0;
        if (isPartial) {
          final rangeHeader = response.headers['content-range'] ?? '';
          final slashIdx = rangeHeader.lastIndexOf('/');
          final parsedTot = slashIdx >= 0
              ? int.tryParse(rangeHeader.substring(slashIdx + 1).trim())
              : null;
          totalBytes =
              parsedTot ?? (existingBytes + (response.contentLength ?? 0));
        } else {
          totalBytes = response.contentLength ?? 0;
        }

        sink = partFile.openWrite(
          mode: isPartial ? FileMode.append : FileMode.write,
        );
        var lastUiUpdateMs = 0;
        await for (final chunk
            in response.stream.timeout(const Duration(seconds: 45))) {
          sink.add(chunk);
          received += chunk.length;
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (mounted && (nowMs - lastUiUpdateMs > 180 || received == totalBytes)) {
            lastUiUpdateMs = nowMs;
            final rxMb = (received / 1048576).toStringAsFixed(1);
            setState(() {
              if (totalBytes > 0) {
                _downloadProgress = (received / totalBytes).clamp(0.0, 1.0);
                final totMb = (totalBytes / 1048576).toStringAsFixed(1);
                final pct = ((received / totalBytes) * 100).round();
                _downloadStatus =
                    'Downloading PDF... $rxMb / $totMb MB ($pct%)\nResume-safe if paused or disconnected';
              } else {
                _downloadProgress = null;
                _downloadStatus = 'Downloading PDF... $rxMb MB';
              }
            });
          }
        }
        await sink.flush();
        await sink.close();
        sink = null;

        final finalLen = await partFile.length();
        if (finalLen < 1024) {
          await partFile.delete();
          throw StateError('Downloaded PDF file appears incomplete.');
        }

        // Verify %PDF- magic header so an HTML webpage isn't cached as corrupt PDF
        final raf = await partFile.open();
        final headerBytes = await raf.read(5);
        await raf.close();
        final headerStr = String.fromCharCodes(headerBytes);
        if (!headerStr.startsWith('%PDF-')) {
          await partFile.delete();
          throw StateError(
            'This URL returned a webpage instead of a raw PDF file. Please use a direct Archive.org, GitHub Releases, or CDN .pdf link.',
          );
        }

        await partFile.rename(destFile.path);
        return;
      } finally {
        await sink?.close();
        client.close();
      }
    }
  }

  Future<void> _initBook() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPage = prefs.getInt('book_last_${widget.book.bookId}') ?? 1;
      final normalizedUrl = BookReaderScreen.normalizeBookUrl(widget.book.pdfUrl);

      // Mode 1: Quran-style page-by-page online template ({001} / {page}) — zero large PDF download!
      if (BookReaderScreen.isPageTemplateUrl(normalizedUrl)) {
        final count = widget.book.totalPages > 0 ? widget.book.totalPages : 1;
        final start = savedPage.clamp(1, count);
        _pageCtrl = PageController(initialPage: start - 1);
        if (!mounted) return;
        setState(() {
          _isPageTemplateMode = true;
          _totalPages = count;
          _currentPage = start;
          _loadingPdf = false;
        });
        return;
      }

      // Mode 2: Resumable local-cached PDF up to 500–600 MB+
      final dir = await getApplicationDocumentsDirectory();
      final booksDir = Directory('${dir.path}/hadith_books');
      if (!await booksDir.exists()) await booksDir.create(recursive: true);
      final file = File('${booksDir.path}/${widget.book.bookId}.pdf');

      if (!await file.exists() || await file.length() < 1024) {
        await _downloadWithResume(normalizedUrl, file);
      }

      int count = widget.book.totalPages;
      try {
        final nativeCount = await _pdfChannel.invokeMethod<int>(
          'getPageCount',
          {'path': file.path},
        );
        if (nativeCount != null && nativeCount > 0) count = nativeCount;
      } catch (_) {}

      if (count <= 0) count = 1;
      final start = savedPage.clamp(1, count);
      _pageCtrl = PageController(initialPage: start - 1);

      if (!mounted) return;
      setState(() {
        _localPdf = file;
        _totalPages = count;
        _currentPage = start;
        _loadingPdf = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingPdf = false;
        _error = ErrorFormatter.friendly(e);
      });
    }
  }

  Future<void> _savePage(int page) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('book_last_${widget.book.bookId}', page);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingPdf) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: Text(widget.book.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_downloadProgress != null)
                  LinearProgressIndicator(
                    value: _downloadProgress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: AppColors.primarySage,
                  )
                else
                  const CircularProgressIndicator(),
                const SizedBox(height: 14),
                Text(
                  _downloadStatus,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_error != null || _localPdf == null) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: Text(widget.book.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline,
                    size: 46, color: AppColors.unlistedRed),
                const SizedBox(height: 10),
                Text(_error ?? 'Could not open PDF.'),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _loadingPdf = true;
                      _error = null;
                    });
                    _initBook();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF5),
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showOverlay = !_showOverlay),
            child: PageView.builder(
              controller: _pageCtrl,
              physics: _zoomScale > 1.05
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: _totalPages,
              onPageChanged: (idx) {
                final pageNum = idx + 1;
                setState(() {
                  _currentPage = pageNum;
                  _zoomScale = 1.0;
                });
                _savePage(pageNum);
              },
              itemBuilder: (_, idx) => _isPageTemplateMode
                  ? _RemoteBookPage(
                      imageUrl: BookReaderScreen.resolvePageImageUrl(
                        BookReaderScreen.normalizeBookUrl(widget.book.pdfUrl),
                        idx + 1,
                      ),
                      nextImageUrl: idx + 1 < _totalPages
                          ? BookReaderScreen.resolvePageImageUrl(
                              BookReaderScreen.normalizeBookUrl(widget.book.pdfUrl),
                              idx + 2,
                            )
                          : null,
                      zoomScale: _zoomScale,
                      onScaleChanged: (s) {
                        if ((s - _zoomScale).abs() > 0.04) {
                          setState(() => _zoomScale = s);
                        }
                      },
                    )
                  : _RenderedPdfPage(
                      pdfPath: _localPdf!.path,
                      pageIndex: idx,
                      zoomScale: _zoomScale,
                      onScaleChanged: (s) {
                        if ((s - _zoomScale).abs() > 0.04) {
                          setState(() => _zoomScale = s);
                        }
                      },
                    ),
            ),
          ),
          if (_showOverlay)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  8,
                  MediaQuery.of(context).padding.top + 6,
                  12,
                  10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryDeep.withValues(alpha: 0.94),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(18),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.book.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Page $_currentPage of $_totalPages • Swipe left/right',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Zoom Out',
                      onPressed: _zoomScale > 1.05
                          ? () => _setZoom(_zoomScale - 0.5)
                          : null,
                      icon: const Icon(Icons.zoom_out_rounded,
                          color: Colors.white),
                    ),
                    GestureDetector(
                      onTap: () => _setZoom(1.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${_zoomScale.toStringAsFixed(1)}x',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Zoom In',
                      onPressed: _zoomScale < 3.45
                          ? () => _setZoom(_zoomScale + 0.5)
                          : null,
                      icon: const Icon(Icons.zoom_in_rounded,
                          color: Colors.white),
                    ),
                    if (!_isPageTemplateMode && _localPdf != null)
                      IconButton(
                        tooltip: 'Delete Cached PDF',
                        onPressed: () async {
                          final file = _localPdf;
                          if (file != null && await file.exists()) {
                            await file.delete();
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Offline PDF cache cleared.'),
                              ),
                            );
                            Navigator.pop(context);
                          }
                        },
                        icon: const Icon(
                          Icons.cleaning_services_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (_showOverlay && _totalPages > 1)
            Positioned(
              left: 12,
              right: 12,
              bottom: MediaQuery.of(context).padding.bottom + 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.softBorder),
                ),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _currentPage > 1
                          ? () => _pageCtrl.previousPage(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOut,
                              )
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Slider(
                        value: _currentPage.toDouble(),
                        min: 1,
                        max: _totalPages.toDouble(),
                        activeColor: AppColors.primarySage,
                        onChanged: (v) => _pageCtrl.jumpToPage(v.round() - 1),
                      ),
                    ),
                    Text(
                      '$_currentPage',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    IconButton(
                      onPressed: _currentPage < _totalPages
                          ? () => _pageCtrl.nextPage(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOut,
                              )
                          : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RenderedPdfPage extends StatefulWidget {
  final String pdfPath;
  final int pageIndex;
  final double zoomScale;
  final ValueChanged<double> onScaleChanged;

  const _RenderedPdfPage({
    required this.pdfPath,
    required this.pageIndex,
    required this.zoomScale,
    required this.onScaleChanged,
  });

  @override
  State<_RenderedPdfPage> createState() => _RenderedPdfPageState();
}

class _RenderedPdfPageState extends State<_RenderedPdfPage> {
  static const _pdfChannel = MethodChannel('com.smartmasjid/pdf_renderer');
  final TransformationController _transformCtrl = TransformationController();
  String? _imagePath;
  String? _err;

  @override
  void initState() {
    super.initState();
    _render();
  }

  @override
  void didUpdateWidget(covariant _RenderedPdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.zoomScale - widget.zoomScale).abs() > 0.01) {
      final current = _transformCtrl.value.getMaxScaleOnAxis();
      if ((current - widget.zoomScale).abs() > 0.02) {
        _transformCtrl.value = Matrix4.diagonal3Values(
          widget.zoomScale,
          widget.zoomScale,
          1.0,
        );
      }
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _render() async {
    try {
      final path = await _pdfChannel.invokeMethod<String>('renderPage', {
        'path': widget.pdfPath,
        'pageIndex': widget.pageIndex,
        'width': 960,
      });
      if (mounted) setState(() => _imagePath = path);
      // Pre-render adjacent page silently for instant page flips
      _pdfChannel.invokeMethod<String>('renderPage', {
        'path': widget.pdfPath,
        'pageIndex': widget.pageIndex + 1,
        'width': 960,
      }).catchError((_) => null);
    } catch (e) {
      if (mounted) setState(() => _err = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_imagePath != null) {
      return InteractiveViewer(
        transformationController: _transformCtrl,
        minScale: 1.0,
        maxScale: 3.5,
        onInteractionEnd: (_) {
          widget.onScaleChanged(_transformCtrl.value.getMaxScaleOnAxis());
        },
        child: Container(
          color: const Color(0xFFFDFBF5),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 20),
          child: Image.file(File(_imagePath!), fit: BoxFit.contain),
        ),
      );
    }
    if (_err != null) {
      return Center(
        child: Text(
          'Page ${widget.pageIndex + 1} preview unavailable',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

class _RemoteBookPage extends StatefulWidget {
  final String imageUrl;
  final String? nextImageUrl;
  final double zoomScale;
  final ValueChanged<double> onScaleChanged;

  const _RemoteBookPage({
    required this.imageUrl,
    this.nextImageUrl,
    required this.zoomScale,
    required this.onScaleChanged,
  });

  @override
  State<_RemoteBookPage> createState() => _RemoteBookPageState();
}

class _RemoteBookPageState extends State<_RemoteBookPage> {
  final TransformationController _transformCtrl = TransformationController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.nextImageUrl != null) {
      precacheImage(
        NetworkImage(widget.nextImageUrl!),
        context,
        onError: (_, __) {},
      );
    }
  }

  @override
  void didUpdateWidget(covariant _RemoteBookPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.zoomScale - widget.zoomScale).abs() > 0.01) {
      final current = _transformCtrl.value.getMaxScaleOnAxis();
      if ((current - widget.zoomScale).abs() > 0.02) {
        _transformCtrl.value = Matrix4.diagonal3Values(
          widget.zoomScale,
          widget.zoomScale,
          1.0,
        );
      }
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      transformationController: _transformCtrl,
      minScale: 1.0,
      maxScale: 3.5,
      onInteractionEnd: (_) {
        widget.onScaleChanged(_transformCtrl.value.getMaxScaleOnAxis());
      },
      child: Container(
        color: const Color(0xFFFDFBF5),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 20),
        child: Image.network(
          widget.imageUrl,
          fit: BoxFit.contain,
          loadingBuilder: (_, child, prog) => prog == null
              ? child
              : const Center(child: CircularProgressIndicator()),
          errorBuilder: (_, __, ___) => const Center(
            child: Text(
              'Unable to load page image. Check your internet connection.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
