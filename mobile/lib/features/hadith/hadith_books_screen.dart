import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';

class HadithBooksScreen extends ConsumerStatefulWidget {
  const HadithBooksScreen({super.key});

  @override
  ConsumerState<HadithBooksScreen> createState() => _HadithBooksScreenState();
}

class _HadithBooksScreenState extends ConsumerState<HadithBooksScreen> {
  static const List<(String name, String arabic, IconData icon)> _books = [
    ('All', 'الكل', Icons.library_books_rounded),
    ('Sahih Bukhari', 'صحيح البخاري', Icons.menu_book_rounded),
    ('Sahih Muslim', 'صحيح مسلم', Icons.mosque_rounded),
    ('Riyad-us Saliheen', 'رياض الصالحين', Icons.spa_rounded),
    ("Sunan An-Nasa'i", 'سنن النسائي', Icons.auto_stories_rounded),
    ('Sunan Ibn Majah', 'سنن ابن ماجه', Icons.balance_rounded),
    ("Jami' at-Tirmidhi", 'جامع الترمذي', Icons.brightness_low_rounded),
  ];

  String _selectedBook = 'All';
  bool _loading = true;
  List<Hadith> _hadiths = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHadiths());
  }

  Future<void> _loadHadiths() async {
    setState(() => _loading = true);
    try {
      final list = await ref
          .read(repositoryProvider)
          .getHadiths(bookName: _selectedBook);
      if (mounted) setState(() => _hadiths = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setAsHomeHadith(Hadith hadith) async {
    try {
      await ref.read(repositoryProvider).setHomeHadith(hadith.hadithId);
      ref.invalidate(homeHadithProvider);
      await _loadHadiths();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${hadith.referenceCode} is now featured on Home!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Bad state: ', ''))),
        );
      }
    }
  }

  Future<void> _deleteHadith(Hadith hadith) async {
    await ref.read(repositoryProvider).deleteHadith(hadith.hadithId);
    ref.invalidate(homeHadithProvider);
    await _loadHadiths();
  }

  Future<void> _openEditorSheet({Hadith? existing}) async {
    final bookNotifier =
        ValueNotifier<String>(existing?.bookName ?? 'Sahih Bukhari');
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
                  existing == null ? 'Add New Hadith (Admin)' : 'Edit Hadith',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<String>(
                  valueListenable: bookNotifier,
                  builder: (_, val, __) => DropdownButtonFormField<String>(
                    initialValue: val,
                    decoration: const InputDecoration(labelText: 'Collection'),
                    items: _books
                        .where((b) => b.$1 != 'All')
                        .map((b) => DropdownMenuItem(
                              value: b.$1,
                              child: Text(b.$1),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) bookNotifier.value = v;
                    },
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: chapterCtrl,
                  decoration: const InputDecoration(labelText: 'Chapter'),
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
                            const InputDecoration(labelText: 'Narrator *'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(
                            labelText: 'Reference (e.g. Bukhari 1) *'),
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
                  subtitle: const Text(
                    'Features this Hadith in the Home Hadith of the Day card',
                  ),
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
                      bookName: bookNotifier.value,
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
      await _loadHadiths();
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
              onPressed: () => _openEditorSheet(),
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Hadith'),
            )
          : null,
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
                      'Hadith Book',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isAdmin)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Admin Editor',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
              children: [
                // Featured Collection Banner
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2B2217), Color(0xFF473725)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_stories_rounded,
                        color: Color(0xFFE7C77C),
                        size: 40,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'صحيح البخاري • Sahih Collections',
                              style: TextStyle(
                                color: Color(0xFFF6E3AF),
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAdmin
                                  ? 'Tap "Feature Home" on any Hadith to pin it on the Home front page.'
                                  : 'Authentic Hadiths verified & curated by Smart Masjid admins.',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Book Categories',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _books.length - 1,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (_, idx) {
                    final b = _books[idx + 1];
                    final selected = _selectedBook == b.$1;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        setState(() {
                          _selectedBook =
                              _selectedBook == b.$1 ? 'All' : b.$1;
                        });
                        _loadHadiths();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.softContainer
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? AppColors.primarySage
                                : AppColors.softBorder,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(b.$3, color: AppColors.primarySage, size: 28),
                            const SizedBox(height: 8),
                            Text(
                              b.$1,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      _selectedBook == 'All' ? 'All Hadiths' : _selectedBook,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedBook != 'All')
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedBook = 'All');
                          _loadHadiths();
                        },
                        child: const Text('Show All'),
                      ),
                  ],
                ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_hadiths.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No Hadiths added in this category yet.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  for (final h in _hadiths)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: h.showOnHome
                              ? AppColors.primarySage
                              : AppColors.softBorder,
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
                                  onSelected: (v) {
                                    if (v == 'home') _setAsHomeHadith(h);
                                    if (v == 'edit') _openEditorSheet(existing: h);
                                    if (v == 'delete') _deleteHadith(h);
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
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Narrated by ${h.narrator}  •  ${h.bookName}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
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
