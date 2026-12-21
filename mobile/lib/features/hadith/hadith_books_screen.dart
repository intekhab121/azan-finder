import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';
import 'book_reader_screen.dart';

class HadithBooksScreen extends ConsumerStatefulWidget {
  const HadithBooksScreen({super.key});

  @override
  ConsumerState<HadithBooksScreen> createState() => _HadithBooksScreenState();
}

class _HadithBooksScreenState extends ConsumerState<HadithBooksScreen> {
  static const _pdfChannel = MethodChannel('com.smartmasjid/pdf_renderer');

  int _partition = 0; // 0 = Hadith Books (PDF), 1 = Hadiths
  bool _loading = true;
  List<HadithBook> _books = const [];
  List<Hadith> _hadiths = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(repositoryProvider);
      final results = await Future.wait([
        repo.getHadithBooks(),
        repo.getHadiths(),
      ]);
      if (mounted) {
        setState(() {
          _books = results[0] as List<HadithBook>;
          _hadiths = results[1] as List<Hadith>;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddDialog() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'What would you like to add?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.softContainer,
                  child: Icon(Icons.picture_as_pdf_rounded,
                      color: AppColors.primarySage),
                ),
                title: const Text('Upload Hadith / Islamic Book (PDF)'),
                subtitle: const Text(
                  'Select a cover image & PDF — converts into swipeable pages automatically.',
                ),
                onTap: () => Navigator.pop(ctx, 'book'),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.softContainer,
                  child: Icon(Icons.auto_stories_rounded,
                      color: AppColors.primarySage),
                ),
                title: const Text('Add Individual Hadith'),
                subtitle: const Text(
                  'Add Arabic + translation and optionally pin to Home front page.',
                ),
                onTap: () => Navigator.pop(ctx, 'hadith'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == 'book') {
      await _openUploadBookDialog();
    } else if (choice == 'hadith') {
      await _openHadithEditorSheet();
    }
  }

  Future<void> _openUploadBookDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    Uint8List? coverBytes;
    File? pdfFile;
    int detectedPages = 0;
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
                  'Upload Hadith Book (PDF + Cover)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
                                  int pages = 0;
                                  try {
                                    pages = await _pdfChannel.invokeMethod<int>(
                                          'getPageCount',
                                          {'path': p},
                                        ) ??
                                        0;
                                  } catch (_) {}
                                  setModal(() {
                                    pdfFile = File(p);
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
                              ? 'PDF ($detectedPages p)'
                              : 'Select PDF *',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: uploading
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().isEmpty ||
                              pdfFile == null) {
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
                            final pdfBytes = await pdfFile!.readAsBytes();
                            final pdfUrl = await repo.uploadMediaBytes(
                              bucket: 'hadith-books',
                              path: '$bookId.pdf',
                              bytes: pdfBytes,
                              contentType: 'application/pdf',
                            );
                            await repo.upsertHadithBook(
                              HadithBook(
                                bookId: bookId,
                                title: titleCtrl.text.trim(),
                                description: descCtrl.text.trim(),
                                coverUrl: coverUrl,
                                pdfUrl: pdfUrl,
                                totalPages: detectedPages,
                              ),
                            );
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (e) {
                            setModal(() => uploading = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text(e.toString())),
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
                      : const Text('Publish Hadith Book'),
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

  Future<void> _openHadithEditorSheet({Hadith? existing}) async {
    final chapterCtrl = TextEditingController(text: existing?.chapter ?? '');
    final arabicCtrl = TextEditingController(text: existing?.arabicText ?? '');
    final englishCtrl = TextEditingController(text: existing?.englishText ?? '');
    final urduCtrl = TextEditingController(text: existing?.urduText ?? '');
    final hindiCtrl = TextEditingController(text: existing?.hindiText ?? '');
    final narratorCtrl = TextEditingController(text: existing?.narrator ?? '');
    final refCtrl = TextEditingController(text: existing?.referenceCode ?? '');
    var showOnHome = existing?.showOnHome ?? true;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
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
                Text(
                  existing == null ? 'Add Hadith (Admin)' : 'Edit Hadith',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: chapterCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Topic / Chapter'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: arabicCtrl,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Arabic Text *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: englishCtrl,
                  maxLines: 3,
                  decoration:
                      const InputDecoration(labelText: 'English Translation *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urduCtrl,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Urdu Translation'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hindiCtrl,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Hindi Translation'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: narratorCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Narrator'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Reference *'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: showOnHome,
                  onChanged: (v) => setModalState(() => showOnHome = v),
                  title: const Text('Show on Home Front Page'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    if (arabicCtrl.text.trim().isEmpty ||
                        englishCtrl.text.trim().isEmpty ||
                        refCtrl.text.trim().isEmpty) {
                      return;
                    }
                    final item = Hadith(
                      hadithId: existing?.hadithId ?? const Uuid().v4(),
                      bookName: 'General',
                      chapter: chapterCtrl.text.trim(),
                      arabicText: arabicCtrl.text.trim(),
                      englishText: englishCtrl.text.trim(),
                      urduText: urduCtrl.text.trim(),
                      hindiText: hindiCtrl.text.trim(),
                      narrator: narratorCtrl.text.trim(),
                      referenceCode: refCtrl.text.trim(),
                      showOnHome: showOnHome,
                    );
                    await ref.read(repositoryProvider).upsertHadith(item);
                    if (ctx.mounted) Navigator.pop(ctx, true);
                  },
                  child: const Text('Save Hadith'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      ref.invalidate(homeHadithProvider);
      await _loadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final isAdmin = session.user?.role == UserRole.superAdmin;
    final lang = session.locale.languageCode;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _openAddDialog,
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Book / Hadith'),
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
                      'Hadith & Books',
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
          // 2 Partitions: Hadith Books (PDF) vs Hadiths
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.menu_book_rounded, size: 18),
                  label: Text('Hadith Books'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.auto_stories_rounded, size: 18),
                  label: Text('Hadiths'),
                ),
              ],
              selected: {_partition},
              onSelectionChanged: (s) => setState(() => _partition = s.first),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _partition == 0
                    ? _buildBooksPartition(isAdmin)
                    : _buildHadithsPartition(isAdmin, lang),
          ),
        ],
      ),
    );
  }

  Widget _buildBooksPartition(bool isAdmin) {
    if (_books.isEmpty) {
      return const Center(
        child: Text(
          'No Hadith Books uploaded yet.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
      itemCount: _books.length,
      itemBuilder: (_, i) {
        final b = _books[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.softBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => BookReaderScreen(book: b)),
            ),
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
                              b.coverUrl!,
                              fit: BoxFit.cover,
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
                                    ? '${b.totalPages} Pages • Swipe Reader'
                                    : 'Swipe Reader',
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
                                  await ref
                                      .read(repositoryProvider)
                                      .deleteHadithBook(b.bookId);
                                  ref.invalidate(hadithBooksProvider);
                                  await _loadAll();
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

  Widget _buildHadithsPartition(bool isAdmin, String lang) {
    if (_hadiths.isEmpty) {
      return const Center(
        child: Text(
          'No individual Hadiths added yet.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
      itemCount: _hadiths.length,
      itemBuilder: (_, i) {
        final h = _hadiths[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: h.showOnHome ? AppColors.primarySage : AppColors.softBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      h.referenceCode,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (h.showOnHome)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.verifiedBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Featured on Home',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.verifiedGreen,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (isAdmin)
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        final repo = ref.read(repositoryProvider);
                        if (v == 'home') {
                          await repo.setHomeHadith(h.hadithId);
                          ref.invalidate(homeHadithProvider);
                          await _loadAll();
                        } else if (v == 'edit') {
                          await _openHadithEditorSheet(existing: h);
                        } else if (v == 'delete') {
                          await repo.deleteHadith(h.hadithId);
                          ref.invalidate(homeHadithProvider);
                          await _loadAll();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'home',
                          child: Text('Show on Home Front Page'),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit Hadith'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete Hadith'),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                h.arabicText,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDeep,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lang == 'ur' && h.urduText.isNotEmpty
                    ? h.urduText
                    : lang == 'hi' && h.hindiText.isNotEmpty
                        ? h.hindiText
                        : h.englishText,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              ),
              if (h.narrator.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Narrated by ${h.narrator}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
