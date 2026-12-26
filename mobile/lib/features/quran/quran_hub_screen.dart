import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';
import 'quran_index_data.dart';
import 'quran_index_screen.dart';
import 'quran_reader_screen.dart';

class QuranHubScreen extends ConsumerStatefulWidget {
  const QuranHubScreen({super.key});

  @override
  ConsumerState<QuranHubScreen> createState() => _QuranHubScreenState();
}

class _QuranHubScreenState extends ConsumerState<QuranHubScreen> {
  int _lastPage = QuranIndexData.firstReadingPage;
  int _visitedCount = 0;
  int _offlinePagesCount = 0;
  bool _downloadingOffline = false;
  bool _cancelOffline = false;
  List<QuranBookmark> _bookmarks = const [];

  @override
  void initState() {
    super.initState();
    _loadState();
    _refreshOfflineCount();
  }

  @override
  void dispose() {
    _cancelOffline = true;
    super.dispose();
  }

  Future<void> _refreshOfflineCount() async {
    final count = await QuranCacheHelper.countCachedPages();
    if (mounted) setState(() => _offlinePagesCount = count);
  }

  Future<void> _startOfflineDownload() async {
    if (_downloadingOffline) {
      setState(() => _cancelOffline = true);
      return;
    }
    setState(() {
      _downloadingOffline = true;
      _cancelOffline = false;
    });
    const batchSize = 8;
    for (var start = 1;
        start <= QuranIndexData.totalMushafPages && !_cancelOffline;
        start += batchSize) {
      final end = (start + batchSize - 1).clamp(1, QuranIndexData.totalMushafPages);
      await Future.wait([
        for (var p = start; p <= end; p++) QuranCacheHelper.ensureCached(p),
      ]);
      final count = await QuranCacheHelper.countCachedPages();
      if (!mounted) return;
      setState(() => _offlinePagesCount = count);
    }
    if (mounted) {
      setState(() => _downloadingOffline = false);
    }
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastPage =
          prefs.getInt('quran_last_page') ?? QuranIndexData.firstReadingPage;
      final visited = prefs.getStringList('quran_visited_pages') ?? const [];
      final rawBm = prefs.getString('local_quran_bookmarks');
      var localBm = <QuranBookmark>[];
      if (rawBm != null && rawBm.isNotEmpty) {
        final decoded = jsonDecode(rawBm) as List;
        localBm = decoded
            .map((e) => QuranBookmark.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      if (!mounted) return;
      // Paint instant local progress & bookmarks without waiting for network
      setState(() {
        _lastPage = lastPage;
        _visitedCount = visited.length;
        _bookmarks = localBm;
      });
      final uid = ref.read(appSessionProvider).user?.uid;
      if (uid != null && uid.isNotEmpty) {
        unawaited(() async {
          try {
            final remote = await ref
                .read(repositoryProvider)
                .getQuranBookmarks(uid)
                .timeout(const Duration(seconds: 5));
            final merged = <int, QuranBookmark>{
              for (final b in localBm) b.mushafPage: b,
              for (final b in remote) b.mushafPage: b,
            };
            if (mounted) {
              setState(() => _bookmarks = merged.values.toList());
            }
          } catch (_) {}
        }());
      }
    } catch (_) {}
  }

  Future<void> _openReader(int page) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
    );
    _loadState();
  }

  Future<void> _openIndex(int tab) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuranIndexScreen(initialTab: tab)),
    );
    _loadState();
  }

  @override
  Widget build(BuildContext context) {
    final progressRatio =
        (_visitedCount / QuranIndexData.lastReadingPage).clamp(0.0, 1.0);
    final progressPct = (progressRatio * 100).round();
    final lastSurah = QuranIndexData.surahForPage(_lastPage);
    final popular = [
      QuranIndexData.surahs[0], // Al-Fatihah
      QuranIndexData.surahs[1], // Al-Baqarah
      QuranIndexData.surahs[17], // Al-Kahf
      QuranIndexData.surahs[35], // Ya-Sin
      QuranIndexData.surahs[54], // Ar-Rahman
      QuranIndexData.surahs[66], // Al-Mulk
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 110,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Quran',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open Mushaf',
                    onPressed: () => _openReader(_lastPage),
                    icon: const Icon(Icons.menu_book_rounded,
                        color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                // Ornamental Quran Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E6844), Color(0xFF1E855B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Column(
                    children: [
                      Text(
                        'الْقُرْآنُ الْكَرِيمُ',
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: Color(0xFFF6DF95),
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'The Holy Quran',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '"Indeed, this Qur\'an guides to what is most straight." — Al-Isra : 9',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _HubTileButton(
                        icon: Icons.format_list_bulleted_rounded,
                        title: 'Surah Index',
                        subtitle: 'Read by 114 Surahs',
                        onTap: () => _openIndex(0),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _HubTileButton(
                        icon: Icons.grid_view_rounded,
                        title: 'Para Index',
                        subtitle: 'Read by 30 Paras',
                        onTap: () => _openIndex(1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Reading Progress + Resume Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              value: progressRatio,
                              strokeWidth: 7,
                              backgroundColor: AppColors.softContainer,
                              color: AppColors.primarySage,
                            ),
                            Text(
                              '$progressPct%',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppColors.primaryDeep,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your Reading Progress',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Last Read: ${lastSurah.englishName} (Page $_lastPage)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: () => _openReader(_lastPage),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primarySage,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: const Text('Resume Reading'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Offline Quran Pack Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softMintTint,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _offlinePagesCount >= QuranIndexData.totalMushafPages
                                ? Icons.offline_pin_rounded
                                : Icons.cloud_download_outlined,
                            color: AppColors.primarySage,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _offlinePagesCount >=
                                          QuranIndexData.totalMushafPages
                                      ? 'Quran Saved Offline'
                                      : 'Save Full Quran Offline',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '$_offlinePagesCount / ${QuranIndexData.totalMushafPages} pages cached locally',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_offlinePagesCount <
                              QuranIndexData.totalMushafPages)
                            FilledButton.tonal(
                              onPressed: _startOfflineDownload,
                              child: Text(
                                _downloadingOffline ? 'Pause' : 'Download',
                              ),
                            ),
                        ],
                      ),
                      if (_downloadingOffline || _offlinePagesCount > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (_offlinePagesCount /
                                    QuranIndexData.totalMushafPages)
                                .clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: Colors.white,
                            color: AppColors.primarySage,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_bookmarks.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Bookmarked Pages',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final b in _bookmarks)
                        ActionChip(
                          avatar: const Icon(
                            Icons.bookmark_rounded,
                            size: 16,
                            color: AppColors.primarySage,
                          ),
                          label: Text('${b.surahName} (p.${b.mushafPage})'),
                          onPressed: () => _openReader(b.mushafPage),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text(
                      'Surah List',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _openIndex(0),
                      child: const Text('See All →'),
                    ),
                  ],
                ),
                for (final s in popular)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: AppColors.softBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => _openReader(s.startPage),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primarySage,
                          child: Text(
                            '${s.number}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          '${s.englishName}  •  ${s.arabicName}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${s.verses} Verses • Para ${s.paraNumber} • Page ${s.startPage}',
                        ),
                        trailing: const Icon(
                          Icons.play_circle_fill_rounded,
                          color: AppColors.primarySage,
                          size: 30,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HubTileButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HubTileButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.softMintTint,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.softBorder),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primarySage, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
