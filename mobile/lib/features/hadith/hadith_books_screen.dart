import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/widgets/mosque_artwork.dart';
import 'book_reader_screen.dart';

class HadithBooksScreen extends ConsumerStatefulWidget {
  const HadithBooksScreen({super.key});

  @override
  ConsumerState<HadithBooksScreen> createState() => _HadithBooksScreenState();
}

class _HadithBooksScreenState extends ConsumerState<HadithBooksScreen> {
  static const _pdfChannel = MethodChannel('com.smartmasjid/pdf_renderer');

  int _partition = 0; // 0 = Hadith Book, 1 = Book
  bool _loading = true;
  List<HadithBook> _books = const [];
  Set<String> _offlineBookIds = const {};

  @override
  void initState() {
    super.initState();
    _loadCachedThenRefresh();
  }

  Future<void> _loadCachedThenRefresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedRaw = prefs.getString('cached_hadith_books_v1');
      if (cachedRaw != null && cachedRaw.isNotEmpty) {
        final decoded = jsonDecode(cachedRaw) as List;
        final cached = decoded
            .map((e) => HadithBook.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted && cached.isNotEmpty) {
          setState(() {
            _books = cached;
            _loading = false;
          });
          unawaited(_refreshOfflineStatus(cached));
        }
      }
    } catch (_) {}
    await _loadAll();
  }

  Future<void> _refreshOfflineStatus(List<HadithBook> books) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final booksDir = Directory('${dir.path}/hadith_books');
      if (!await booksDir.exists()) return;
      final cachedIds = <String>{};
      for (final b in books) {
        final f = File('${booksDir.path}/${b.bookId}.pdf');
        if (await f.exists() && await f.length() > 1000) {
          cachedIds.add(b.bookId);
        }
      }
      if (mounted) setState(() => _offlineBookIds = cachedIds);
    } catch (_) {}
  }

  Future<void> _loadAll() async {
    if (_books.isEmpty && mounted) setState(() => _loading = true);
    try {
      final books = await ref
          .read(repositoryProvider)
          .getHadithBooks()
          .timeout(const Duration(seconds: 8));
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'cached_hadith_books_v1',
          jsonEncode([for (final b in books) b.toMap()]),
        );
      } catch (_) {}
      if (mounted) {
        setState(() => _books = books);
        unawaited(_refreshOfflineStatus(books));
        // Pre-warm lightweight thumbnail covers without competing with a large PDF download
        for (final b in books.take(8)) {
          final cover = b.coverUrl;
          if (cover != null && cover.isNotEmpty) {
            unawaited(
              precacheImage(
                NetworkImage(_optimizeCoverUrl(cover)),
                context,
                onError: (_, __) {},
              ).catchError((_) {}),
            );
          }
        }
      }
    } catch (e) {
      if (mounted && _books.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.unlistedRed,
            content: Text(ErrorFormatter.friendly(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openUploadBookDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final externalUrlCtrl = TextEditingController();
    final totalPagesCtrl = TextEditingController();
    var category = _partition == 0 ? 'hadith_book' : 'book';
    Uint8List? coverBytes;
    File? pdfFile;
    int detectedPages = 0;
    double pdfSizeMb = 0;
    bool uploading = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Upload PDF Book',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'hadith_book',
                      icon: Icon(Icons.auto_stories_rounded, size: 17),
                      label: Text('Hadith Book'),
                    ),
                    ButtonSegment(
                      value: 'book',
                      icon: Icon(Icons.menu_book_rounded, size: 17),
                      label: Text('Book'),
                    ),
                  ],
                  selected: {category},
                  onSelectionChanged: uploading
                      ? null
                      : (s) => setModal(() => category = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Book Title *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Short Description'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final pick = await ImagePicker().pickImage(
                                  source: ImageSource.gallery,
                                  maxWidth: 800,
                                  imageQuality: 80,
                                );
                                if (pick != null) {
                                  final b = await pick.readAsBytes();
                                  setModal(() => coverBytes = b);
                                }
                              },
                        icon: Icon(
                          coverBytes != null
                              ? Icons.check_circle_rounded
                              : Icons.image_outlined,
                          size: 18,
                        ),
                        label: Text(
                          coverBytes != null ? 'Cover Ready' : 'Cover Image',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final picked = await FilePicker.pickFile(
                                  type: FileType.custom,
                                  allowedExtensions: ['pdf'],
                                );
                                final p = picked?.path;
                                if (p != null) {
                                  final candidate = File(p);
                                  final lenBytes = await candidate.length();
                                  final sizeMb = lenBytes / 1048576;
                                  if (lenBytes > 48 * 1024 * 1024) {
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          duration: const Duration(seconds: 6),
                                          backgroundColor: AppColors.unlistedRed,
                                          content: Text(
                                            'PDF is ${sizeMb.toStringAsFixed(1)} MB (direct upload max is 48 MB). Host huge 500–600 MB books free on Archive.org or GitHub Releases and paste the HTTPS link below.',
                                          ),
                                        ),
                                      );
                                    }
                                    return;
                                  }
                                  int pages = 0;
                                  try {
                                    pages = await _pdfChannel.invokeMethod<int>(
                                          'getPageCount',
                                          {'path': p},
                                        ) ??
                                        0;
                                  } catch (_) {}
                                  setModal(() {
                                    pdfFile = candidate;
                                    pdfSizeMb = sizeMb;
                                    detectedPages = pages;
                                    if (titleCtrl.text.trim().isEmpty) {
                                      titleCtrl.text =
                                          picked!.name.replaceAll('.pdf', '');
                                    }
                                  });
                                }
                              },
                        icon: Icon(
                          pdfFile != null
                              ? Icons.check_circle_rounded
                              : Icons.upload_file_rounded,
                          size: 18,
                        ),
                        label: Text(
                          pdfFile != null
                              ? 'PDF (${pdfSizeMb.toStringAsFixed(1)} MB • $detectedPages p)'
                              : 'Select PDF *',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: externalUrlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Large Book HTTPS Link (500 MB+ PDF or p_{001}.jpg)',
                    hintText: 'https://archive.org/download/.../bukhari.pdf',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: totalPagesCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Total Pages (required only for p_{001}.jpg links)',
                    hintText: 'e.g. 850',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: uploading
                      ? null
                      : () async {
                          final extUrl = externalUrlCtrl.text.trim();
                          final hasValidExtUrl = extUrl.startsWith('https://');
                          if (titleCtrl.text.trim().isEmpty ||
                              (pdfFile == null && !hasValidExtUrl)) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Enter title and select a PDF or paste an https:// CDN PDF URL.'),
                              ),
                            );
                            return;
                          }
                          setModal(() => uploading = true);
                          try {
                            final repo = ref.read(repositoryProvider);
                            final bookId =
                                'book_${const Uuid().v4().substring(0, 8)}';
                            String? coverUrl;
                            if (coverBytes != null) {
                              coverUrl = await repo.uploadMediaBytes(
                                bucket: 'hadith-books',
                                path: '${bookId}_cover.jpg',
                                bytes: coverBytes!,
                              );
                            }
                            late final String pdfUrl;
                            if (hasValidExtUrl) {
                              pdfUrl = extUrl;
                            } else {
                              final len = await pdfFile!.length();
                              if (len > 48 * 1024 * 1024) {
                                throw StateError(
                                  'PDF exceeds 48 MB direct upload cap. Host huge books on Archive.org or GitHub Releases and paste the HTTPS URL.',
                                );
                              }
                              final pdfBytes = await pdfFile!.readAsBytes();
                              pdfUrl = await repo.uploadMediaBytes(
                                bucket: 'hadith-books',
                                path: '$bookId.pdf',
                                bytes: pdfBytes,
                                contentType: 'application/pdf',
                              );
                            }
                            final manualPages =
                                int.tryParse(totalPagesCtrl.text.trim()) ?? 0;
                            await repo.upsertHadithBook(
                              HadithBook(
                                bookId: bookId,
                                title: titleCtrl.text.trim(),
                                description: descCtrl.text.trim(),
                                category: category,
                                coverUrl: coverUrl,
                                pdfUrl: pdfUrl,
                                totalPages: detectedPages > 0
                                    ? detectedPages
                                    : manualPages,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (e) {
                            setModal(() => uploading = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppColors.unlistedRed,
                                  content: Text(ErrorFormatter.friendly(e)),
                                ),
                              );
                            }
                          }
                        },
                  child: uploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Publish Book'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(hadithBooksProvider);
      await _loadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final isAdmin = session.user?.role == UserRole.superAdmin;
    final activeCategory = _partition == 0 ? 'hadith_book' : 'book';
    final filteredBooks =
        _books.where((b) => b.category == activeCategory).toList();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _openUploadBookDialog,
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Book'),
            )
          : null,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 112,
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
                      'Books',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 2 Partitions: Hadith Book vs Book
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.auto_stories_rounded, size: 18),
                  label: Text('Hadith Book'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.menu_book_rounded, size: 18),
                  label: Text('Book'),
                ),
              ],
              selected: {_partition},
              onSelectionChanged: (s) => setState(() => _partition = s.first),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _buildBooksList(filteredBooks, isAdmin),
          ),
        ],
      ),
    );
  }

  static String _optimizeCoverUrl(String url) {
    final trimmed = url.trim();
    const marker = '/image/upload/';
    if (trimmed.contains('res.cloudinary.com') &&
        trimmed.contains(marker) &&
        !trimmed.contains('/image/upload/w_')) {
      return trimmed.replaceFirst(marker, '/image/upload/w_240,c_limit,f_auto,q_auto:good/');
    }
    return trimmed;
  }

  Widget _buildBooksList(List<HadithBook> items, bool isAdmin) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _partition == 0
                ? 'No Hadith books uploaded yet.'
                : 'No Islamic books uploaded yet.',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final b = items[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.softBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BookReaderScreen(book: b)),
              );
              unawaited(_refreshOfflineStatus(_books));
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 66,
                      height: 92,
                      color: AppColors.softMintTint,
                      child: b.coverUrl != null && b.coverUrl!.isNotEmpty
                          ? Image.network(
                              _optimizeCoverUrl(b.coverUrl!),
                              fit: BoxFit.cover,
                              cacheWidth: 240,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.menu_book_rounded,
                                color: AppColors.primarySage,
                                size: 32,
                              ),
                            )
                          : const Icon(
                              Icons.menu_book_rounded,
                              color: AppColors.primarySage,
                              size: 32,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                        if (b.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            b.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.softContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                b.totalPages > 0
                                    ? '${b.totalPages} Pages${_offlineBookIds.contains(b.bookId) ? ' • Offline ✓' : ''}'
                                    : (_offlineBookIds.contains(b.bookId)
                                        ? 'Offline Ready ✓'
                                        : 'Swipe Reader'),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDeep,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (isAdmin)
                              IconButton(
                                tooltip: 'Delete Book',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.unlistedRed,
                                ),
                                onPressed: () async {
                                  try {
                                    await ref
                                        .read(repositoryProvider)
                                        .deleteHadithBook(b.bookId);
                                    ref.invalidate(hadithBooksProvider);
                                    await _loadAll();
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          backgroundColor:
                                              AppColors.unlistedRed,
                                          content:
                                              Text(ErrorFormatter.friendly(e)),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
