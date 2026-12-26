import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import 'quran_index_data.dart';

class QuranReaderScreen extends ConsumerStatefulWidget {
  final int initialPage;

  const QuranReaderScreen({
    super.key,
    this.initialPage = QuranIndexData.firstReadingPage,
  });

  @override
  ConsumerState<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends ConsumerState<QuranReaderScreen> {
  late final PageController _pageController;
  late int _currentPage;
  bool _showOverlay = true;
  List<QuranBookmark> _bookmarks = const [];

  @override
  void initState() {
    super.initState();
    _currentPage =
        widget.initialPage.clamp(1, QuranIndexData.totalMushafPages);
    _pageController = PageController(initialPage: _currentPage - 1);
    _recordProgress(_currentPage);
    _loadBookmarks();
    _prefetchNeighbors(_currentPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _recordProgress(int mushafPage) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_last_page', mushafPage);
      final visited = prefs.getStringList('quran_visited_pages') ?? <String>[];
      final key = '$mushafPage';
      if (!visited.contains(key)) {
        visited.add(key);
        await prefs.setStringList('quran_visited_pages', visited);
      }
    } catch (_) {}
  }

  Future<void> _loadBookmarks() async {
    final uid = ref.read(appSessionProvider).user?.uid;
    final local = await _loadLocalBookmarks();
    if (uid != null && uid.isNotEmpty) {
      try {
        final remote =
            await ref.read(repositoryProvider).getQuranBookmarks(uid);
        final merged = <int, QuranBookmark>{
          for (final b in local) b.mushafPage: b,
          for (final b in remote) b.mushafPage: b,
        };
        if (mounted) {
          setState(() => _bookmarks = merged.values.toList()
            ..sort((a, b) => a.mushafPage.compareTo(b.mushafPage)));
        }
        return;
      } catch (_) {}
    }
    if (mounted) setState(() => _bookmarks = local);
  }

  Future<List<QuranBookmark>> _loadLocalBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('local_quran_bookmarks');
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List;
      return decoded
          .map((e) => QuranBookmark.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => a.mushafPage.compareTo(b.mushafPage));
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveLocalBookmarks(List<QuranBookmark> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'local_quran_bookmarks',
        jsonEncode([
          for (final b in list)
            {
              ...b.toMap(),
              'created_at': b.createdAt.toIso8601String(),
            },
        ]),
      );
    } catch (_) {}
  }

  bool get _isCurrentBookmarked =>
      _bookmarks.any((b) => b.mushafPage == _currentPage);

  Future<void> _toggleBookmark() async {
    final surah = QuranIndexData.surahForPage(_currentPage);
    final uid = ref.read(appSessionProvider).user?.uid ?? 'guest';
    final existing =
        _bookmarks.where((b) => b.mushafPage == _currentPage).firstOrNull;

    if (existing != null) {
      final updated =
          _bookmarks.where((b) => b.mushafPage != _currentPage).toList();
      setState(() => _bookmarks = updated);
      await _saveLocalBookmarks(updated);
      if (uid != 'guest') {
        try {
          await ref
              .read(repositoryProvider)
              .deleteQuranBookmark(existing.bookmarkId);
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed bookmark on page $_currentPage')),
        );
      }
      return;
    }

    final bm = QuranBookmark(
      bookmarkId: const Uuid().v4(),
      uid: uid,
      mushafPage: _currentPage,
      surahNumber: surah.number,
      surahName: surah.englishName,
      note: 'Para ${QuranIndexData.paraForPage(_currentPage).number}',
      createdAt: DateTime.now(),
    );
    final updated = [bm, ..._bookmarks]
      ..sort((a, b) => a.mushafPage.compareTo(b.mushafPage));
    setState(() => _bookmarks = updated);
    await _saveLocalBookmarks(updated);
    if (uid != 'guest') {
      try {
        await ref.read(repositoryProvider).addQuranBookmark(bm);
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bookmarked ${surah.englishName} (Page $_currentPage)',
          ),
        ),
      );
    }
  }

  Future<void> _prefetchNeighbors(int page) async {
    final targets = [page + 1, page + 2, page + 3, page - 1]
        .where((n) => n >= 1 && n <= QuranIndexData.totalMushafPages)
        .toList();
    await Future.wait([
      for (final n in targets) _MushafPageImage.ensureCached(n),
    ]);
  }

  void _jumpToPage(int mushafPage) {
    final safe = mushafPage.clamp(1, QuranIndexData.totalMushafPages);
    _pageController.animateToPage(
      safe - 1,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _openBookmarksSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bookmarks_rounded,
                    color: AppColors.primarySage),
                const SizedBox(width: 8),
                const Text(
                  'Saved Quran Bookmarks',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _toggleBookmark();
                  },
                  icon: Icon(
                    _isCurrentBookmarked
                        ? Icons.bookmark_remove_outlined
                        : Icons.bookmark_add_outlined,
                    size: 18,
                  ),
                  label: Text(_isCurrentBookmarked ? 'Remove' : 'Add Current'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_bookmarks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No bookmarks yet. Tap the bookmark icon on any page to save it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _bookmarks.length,
                  itemBuilder: (_, i) {
                    final b = _bookmarks[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.softContainer,
                        child: Text(
                          '${b.mushafPage}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                      ),
                      title: Text(b.surahName),
                      subtitle: Text('Page ${b.mushafPage} • ${b.note ?? ''}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.pop(ctx);
                        _jumpToPage(b.mushafPage);
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surah = QuranIndexData.surahForPage(_currentPage);
    final para = QuranIndexData.paraForPage(_currentPage);

    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF5),
      body: Stack(
        children: [
          // Real RTL Arabic Mushaf Swipe: swipe Left->Right or Right->Left naturally
          GestureDetector(
            onTap: () => setState(() => _showOverlay = !_showOverlay),
            child: PageView.builder(
              controller: _pageController,
              reverse: true,
              itemCount: QuranIndexData.totalMushafPages,
              onPageChanged: (idx) {
                final pageNum = idx + 1;
                setState(() => _currentPage = pageNum);
                _recordProgress(pageNum);
                _prefetchNeighbors(pageNum);
              },
              itemBuilder: (_, idx) {
                final mushafPage = idx + 1;
                return _MushafPageImage(mushafPage: mushafPage);
              },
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
                  8,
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
                            '${surah.englishName}  •  ${surah.arabicName}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Para ${para.number} • Page $_currentPage of ${QuranIndexData.totalMushafPages} • Swipe to turn page',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bookmarks',
                      onPressed: _openBookmarksSheet,
                      icon: const Icon(
                        Icons.bookmarks_outlined,
                        color: Colors.white,
                      ),
                    ),
                    IconButton(
                      tooltip: _isCurrentBookmarked
                          ? 'Remove Bookmark'
                          : 'Bookmark This Page',
                      onPressed: _toggleBookmark,
                      icon: Icon(
                        _isCurrentBookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        color: _isCurrentBookmarked
                            ? const Color(0xFFF3CF6B)
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_showOverlay)
            Positioned(
              left: 12,
              right: 12,
              bottom: MediaQuery.of(context).padding.bottom + 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.softBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Next Page (Left)',
                      onPressed: _currentPage < QuranIndexData.totalMushafPages
                          ? () => _jumpToPage(_currentPage + 1)
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Slider(
                        value: _currentPage.toDouble(),
                        min: 1,
                        max: QuranIndexData.totalMushafPages.toDouble(),
                        activeColor: AppColors.primarySage,
                        onChanged: (v) => _jumpToPage(v.round()),
                      ),
                    ),
                    Text(
                      '$_currentPage',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Previous Page (Right)',
                      onPressed: _currentPage > 1
                          ? () => _jumpToPage(_currentPage - 1)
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

class QuranCacheHelper {
  QuranCacheHelper._();

  static final Map<int, File> _memoryCache = {};
  static Directory? _cacheDir;

  static Future<Directory> cacheDirectory() async {
    if (_cacheDir != null) return _cacheDir!;
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/quran_pages');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    _cacheDir = cacheDir;
    return cacheDir;
  }

  static Future<int> countCachedPages() async {
    try {
      final dir = await cacheDirectory();
      return await dir
          .list()
          .where((e) => e is File && e.path.endsWith('.jpg'))
          .length;
    } catch (_) {
      return 0;
    }
  }

  static Future<File?> ensureCached(int page) async {
    final inMem = _memoryCache[page];
    if (inMem != null) return inMem;
    try {
      final cacheDir = await cacheDirectory();
      final file = File('${cacheDir.path}/${QuranIndexData.pageFileName(page)}');
      if (await file.exists() && await file.length() > 1000) {
        _memoryCache[page] = file;
        return file;
      }
      final res = await http
          .get(Uri.parse(QuranIndexData.pageUrl(page)))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200 && res.bodyBytes.length > 1000) {
        await file.writeAsBytes(res.bodyBytes, flush: true);
        _memoryCache[page] = file;
        return file;
      }
    } catch (_) {}
    return null;
  }
}

class _MushafPageImage extends StatefulWidget {
  final int mushafPage;

  const _MushafPageImage({required this.mushafPage});

  static Future<File?> ensureCached(int page) =>
      QuranCacheHelper.ensureCached(page);

  @override
  State<_MushafPageImage> createState() => _MushafPageImageState();
}

class _MushafPageImageState extends State<_MushafPageImage> {
  File? _cachedFile;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final file = await _MushafPageImage.ensureCached(widget.mushafPage);
    if (!mounted) return;
    if (file != null) {
      setState(() {
        _cachedFile = file;
        _failed = false;
      });
    } else {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 4.0,
      child: LayoutBuilder(
        builder: (context, constraints) => Container(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          color: const Color(0xFFFDFBF5),
          child: _cachedFile != null
              ? SingleChildScrollView(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top + 4,
                    bottom: MediaQuery.of(context).padding.bottom + 8,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight -
                          MediaQuery.of(context).padding.vertical -
                          12,
                    ),
                    child: Center(
                      child: Image.file(
                        _cachedFile!,
                        width: constraints.maxWidth,
                        fit: BoxFit.fitWidth,
                      ),
                    ),
                  ),
                )
              : Center(
                  child: _failed
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.menu_book_rounded,
                              size: 52,
                              color: AppColors.primarySage,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Mushaf Page ${widget.mushafPage}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Connect to the internet once to cache this page offline.',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.tonal(
                              onPressed: () {
                                setState(() => _failed = false);
                                _load();
                              },
                              child: const Text('Retry Download'),
                            ),
                          ],
                        )
                      : const Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 10),
                            Text(
                              'Loading Mushaf page...',
                              style:
                                  TextStyle(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                ),
        ),
      ),
    );
  }
}
