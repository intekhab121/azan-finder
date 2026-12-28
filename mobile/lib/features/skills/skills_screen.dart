import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../hadith/hadith_books_screen.dart';
import '../quran/quran_hub_screen.dart';

IconData _skillIconForKey(String key) => switch (key) {
      'python' => Icons.terminal_rounded,
      'web' => Icons.code_rounded,
      'ai' => Icons.psychology_outlined,
      'excel' => Icons.table_chart_outlined,
      'design' => Icons.palette_outlined,
      'comm' => Icons.forum_outlined,
      'business' => Icons.trending_up_rounded,
      'deen' => Icons.mosque_outlined,
      'live' => Icons.live_tv_rounded,
      _ => Icons.school_outlined,
    };

Color _skillColorForKey(String key) => switch (key) {
      'python' => const Color(0xFF1F6FEB),
      'web' => const Color(0xFF135D41),
      'ai' => const Color(0xFF1D6A96),
      'excel' => const Color(0xFF1F7A4D),
      'design' => const Color(0xFF7B4B94),
      'comm' => const Color(0xFF284B63),
      'business' => const Color(0xFFD59B38),
      _ => AppColors.primarySage,
    };

class SkillsScreen extends ConsumerStatefulWidget {
  final bool embeddedInTab;

  const SkillsScreen({super.key, this.embeddedInTab = false});

  @override
  ConsumerState<SkillsScreen> createState() => _SkillsScreenState();
}

class _SkillsScreenState extends ConsumerState<SkillsScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedPill = 'skills'; // 'skills' | 'education' | 'coding' | 'design' | 'business'
  int _reloadSeed = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddSkillDialog() async {
    final titleCtrl = TextEditingController();
    final subCtrl = TextEditingController();
    var categoryKey = 'python';
    Uint8List? pickedIconBytes;
    var saving = false;
    String? errorMsg;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Add More Skill'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Skill Name *',
                    hintText: 'e.g. Python, Mobile Repair, Arabic Grammar',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: subCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Short Subtitle',
                    hintText: 'e.g. Beginner to Pro Classes',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: categoryKey,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'python', child: Text('Coding & AI')),
                    DropdownMenuItem(value: 'web', child: Text('Web Development')),
                    DropdownMenuItem(value: 'excel', child: Text('Excel & Data')),
                    DropdownMenuItem(value: 'design', child: Text('Design & Media')),
                    DropdownMenuItem(value: 'comm', child: Text('Communication & English')),
                    DropdownMenuItem(value: 'business', child: Text('Career & Business')),
                    DropdownMenuItem(value: 'deen', child: Text('Islamic Studies')),
                    DropdownMenuItem(value: 'code', child: Text('General')),
                  ],
                  onChanged: (v) => setLocal(() => categoryKey = v ?? categoryKey),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.softMintTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.softBorder),
                      ),
                      child: pickedIconBytes != null
                          ? Image.memory(pickedIconBytes!, fit: BoxFit.cover)
                          : Icon(
                              _skillIconForKey(categoryKey),
                              color: _skillColorForKey(categoryKey),
                              size: 26,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final file = await ImagePicker().pickImage(
                                  source: ImageSource.gallery,
                                  maxWidth: 400,
                                  imageQuality: 85,
                                );
                                if (file == null) return;
                                final bytes = await file.readAsBytes();
                                setLocal(() => pickedIconBytes = bytes);
                              },
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(
                          pickedIconBytes == null
                              ? 'Upload Icon (Gallery)'
                              : 'Change Icon',
                        ),
                      ),
                    ),
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: AppColors.unlistedRed,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final title = titleCtrl.text.trim();
                      if (title.isEmpty) {
                        setLocal(() => errorMsg = 'Enter a skill name.');
                        return;
                      }
                      setLocal(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        final repo = ref.read(repositoryProvider);
                        final id = 'skill_${const Uuid().v4().substring(0, 8)}';
                        String? uploadedIconUrl;
                        if (pickedIconBytes != null) {
                          uploadedIconUrl = await repo.uploadMediaBytes(
                            bucket: 'masjid-media',
                            path: 'skill_icons/$id.jpg',
                            bytes: pickedIconBytes!,
                            contentType: 'image/jpeg',
                          );
                        }
                        await repo.upsertSkillCategory(
                          SkillCategory(
                            categoryId: id,
                            title: title,
                            subtitle: subCtrl.text.trim(),
                            iconKey: categoryKey,
                            iconUrl: uploadedIconUrl,
                            sortOrder:
                                DateTime.now().millisecondsSinceEpoch ~/ 1000,
                          ),
                        );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setLocal(() {
                          saving = false;
                          errorMsg = ErrorFormatter.friendly(e);
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Skill'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _reloadSeed++);
    }
  }

  bool _matchesPill(SkillCategory c) {
    if (_selectedPill == 'skills' || _selectedPill == 'education') return true;
    if (_selectedPill == 'coding') {
      return ['python', 'web', 'ai', 'code'].contains(c.iconKey);
    }
    if (_selectedPill == 'design') {
      return c.iconKey == 'design';
    }
    if (_selectedPill == 'business') {
      return ['excel', 'comm', 'business'].contains(c.iconKey);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final session = ref.watch(appSessionProvider);
    final isAdmin = session.user?.role == UserRole.superAdmin;
    final query = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 122,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                widget.embeddedInTab ? 16 : 8,
                10,
                14,
                16,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      if (!widget.embeddedInTab)
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      const Icon(Icons.school_rounded,
                          color: Color(0xFFF5D587), size: 24),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Academic',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Skills & Islamic Education',
                              style: TextStyle(
                                color: Color(0xFFDCEADF),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (isAdmin)
                        TextButton.icon(
                          onPressed: _showAddSkillDialog,
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              color: Color(0xFFF5D587), size: 18),
                          label: const Text(
                            'Add Skill',
                            style: TextStyle(
                              color: Color(0xFFF5D587),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.embeddedInTab ? 0 : 8,
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search skills, Quran, or Hadith books...',
                        prefixIcon: Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // Horizontal Category Filter Pills matching Ilmora Academic screen
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _TopSkillPill(
                        label: 'Skills',
                        selected: _selectedPill == 'skills',
                        onTap: () => setState(() => _selectedPill = 'skills'),
                      ),
                      const SizedBox(width: 8),
                      _TopSkillPill(
                        label: 'Education',
                        selected: _selectedPill == 'education',
                        onTap: () =>
                            setState(() => _selectedPill = 'education'),
                      ),
                      const SizedBox(width: 8),
                      _TopSkillPill(
                        label: 'Coding & AI',
                        selected: _selectedPill == 'coding',
                        onTap: () => setState(() => _selectedPill = 'coding'),
                      ),
                      const SizedBox(width: 8),
                      _TopSkillPill(
                        label: 'Design',
                        selected: _selectedPill == 'design',
                        onTap: () => setState(() => _selectedPill = 'design'),
                      ),
                      const SizedBox(width: 8),
                      _TopSkillPill(
                        label: 'Career',
                        selected: _selectedPill == 'business',
                        onTap: () => setState(() => _selectedPill = 'business'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Hero Card matching "Upgrade Your Skills for a Better Future"
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF062E20), Color(0xFF156143)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryDeep.withValues(alpha: 0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Upgrade Your Skills\nfor a Better Future',
                              style: TextStyle(
                                color: Color(0xFFFCF7E8),
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Learn • Practice • Grow',
                              style: TextStyle(
                                color: Color(0xFFF3D48B),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF3D48B),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Text(
                                'Explore Skills ->',
                                style: TextStyle(
                                  color: Color(0xFF062E20),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFF0D48C).withValues(alpha: 0.45),
                          ),
                        ),
                        child: const Icon(
                          Icons.laptop_mac_rounded,
                          color: Color(0xFFF7E0A3),
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                if (_selectedPill == 'education') ...[
                  _EducationResourcesSection(
                    onOpenQuran: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QuranHubScreen()),
                    ),
                    onOpenBooks: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HadithBooksScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                Row(
                  children: [
                    const Text(
                      'Skills Categories',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (isAdmin)
                      TextButton.icon(
                        onPressed: _showAddSkillDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add More Skill'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                FutureBuilder<List<SkillCategory>>(
                  key: ValueKey('skills_$_reloadSeed'),
                  future: repo.getSkillCategories(),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    final all = snap.data ?? const [];
                    final filtered = all.where((c) {
                      if (!_matchesPill(c)) return false;
                      if (query.isEmpty) return true;
                      return c.title.toLowerCase().contains(query) ||
                          c.subtitle.toLowerCase().contains(query);
                    }).toList();

                    if (filtered.isEmpty) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              const Text('No skill categories match your filter.'),
                              if (isAdmin) ...[
                                const SizedBox(height: 10),
                                FilledButton.icon(
                                  onPressed: _showAddSkillDialog,
                                  icon: const Icon(Icons.add_rounded),
                                  label: const Text('Add More Skill'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length + (isAdmin ? 1 : 0),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.84,
                      ),
                      itemBuilder: (_, idx) {
                        if (isAdmin && idx == filtered.length) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _showAddSkillDialog,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.accentGoldBg,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.accentGold.withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_circle_outline_rounded,
                                    color: AppColors.primaryDeep,
                                    size: 30,
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Add More\nSkill',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryDeep,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        final cat = filtered[idx];
                        final tint = _skillColorForKey(cat.iconKey);
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onLongPress: !isAdmin
                              ? null
                              : () async {
                                  final del = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text('Remove "${cat.title}"?'),
                                      content: const Text(
                                        'This will also remove its linked videos.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                AppColors.unlistedRed,
                                          ),
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (del == true) {
                                    await repo.deleteSkillCategory(cat.categoryId);
                                    if (mounted) setState(() => _reloadSeed++);
                                  }
                                },
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => SkillVideosScreen(category: cat),
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.softBorder),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: tint.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: (cat.iconUrl != null &&
                                          cat.iconUrl!.isNotEmpty)
                                      ? Image.network(
                                          cat.iconUrl!,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Icon(
                                            _skillIconForKey(cat.iconKey),
                                            color: tint,
                                            size: 25,
                                          ),
                                        )
                                      : Icon(
                                          _skillIconForKey(cat.iconKey),
                                          color: tint,
                                          size: 25,
                                        ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  cat.title,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.2,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                if (_selectedPill != 'education') ...[
                  const SizedBox(height: 20),
                  _EducationResourcesSection(
                    onOpenQuran: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QuranHubScreen()),
                    ),
                    onOpenBooks: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HadithBooksScreen(),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EducationResourcesSection extends StatelessWidget {
  final VoidCallback onOpenQuran;
  final VoidCallback onOpenBooks;

  const _EducationResourcesSection({
    required this.onOpenQuran,
    required this.onOpenBooks,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(
              Icons.menu_book_rounded,
              color: AppColors.primarySage,
              size: 19,
            ),
            SizedBox(width: 6),
            Text(
              'Education Resources',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primarySage.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.primarySage,
              ),
            ),
            title: const Text(
              'Holy Quran (Online Reader)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            subtitle: const Text(
              'Surah & Para Index • Bookmarks • 614 Pages',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenQuran,
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            leading: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.accentGoldBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.auto_stories_rounded,
                color: AppColors.primaryDeep,
              ),
            ),
            title: const Text(
              'Hadith & Islamic Books',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
            ),
            subtitle: const Text(
              'Authentic Collections & Study PDFs',
              style: TextStyle(fontSize: 12),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: onOpenBooks,
          ),
        ),
      ],
    );
  }
}

class _TopSkillPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TopSkillPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySage : AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.primarySage : AppColors.softBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class SkillVideosScreen extends ConsumerStatefulWidget {
  final SkillCategory category;

  const SkillVideosScreen({super.key, required this.category});

  @override
  ConsumerState<SkillVideosScreen> createState() => _SkillVideosScreenState();
}

class _SkillVideosScreenState extends ConsumerState<SkillVideosScreen> {
  int _reloadSeed = 0;

  Future<void> _showAddLinkDialog() async {
    final titleCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    final durationCtrl = TextEditingController();
    var isLive = false;
    var saving = false;
    String? errorMsg;

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Add YouTube Link — ${widget.category.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Class / Video Title *',
                    hintText: 'e.g. Complete Python Course in 3 Hours',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'YouTube Video / Live Link *',
                    hintText: 'https://youtu.be/... or youtube.com/watch?v=...',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: durationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Video Duration / Time *',
                    hintText: 'e.g. 2h 45m or 03:20:00',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('This is a Live Class'),
                  value: isLive,
                  onChanged: (v) => setLocal(() => isLive = v ?? false),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: AppColors.unlistedRed,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final title = titleCtrl.text.trim();
                      final url = urlCtrl.text.trim();
                      final duration = durationCtrl.text.trim();
                      final ytId = SkillVideo.extractYoutubeId(url);
                      if (title.isEmpty || url.isEmpty) {
                        setLocal(() =>
                            errorMsg = 'Enter title and YouTube link.');
                        return;
                      }
                      if (ytId.isEmpty) {
                        setLocal(() => errorMsg =
                            'Please paste a valid YouTube video or live link.');
                        return;
                      }
                      setLocal(() {
                        saving = true;
                        errorMsg = null;
                      });
                      try {
                        await ref.read(repositoryProvider).upsertSkillVideo(
                              SkillVideo(
                                videoId:
                                    'vid_${const Uuid().v4().substring(0, 8)}',
                                categoryId: widget.category.categoryId,
                                title: title,
                                youtubeUrl: url,
                                youtubeId: ytId,
                                durationLabel: duration.isNotEmpty
                                    ? duration
                                    : (isLive ? 'LIVE' : 'Class'),
                                isLive: isLive,
                                createdAt: DateTime.now(),
                              ),
                            );
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setLocal(() {
                          saving = false;
                          errorMsg = ErrorFormatter.friendly(e);
                        });
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Add Link'),
            ),
          ],
        ),
      ),
    );
    if (added == true && mounted) {
      setState(() => _reloadSeed++);
    }
  }

  Future<void> _openYoutube(String rawUrl) async {
    final uri = Uri.parse(rawUrl.trim());
    final launched =
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      await launchUrl(uri, mode: LaunchMode.platformDefault);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final isAdmin =
        ref.watch(appSessionProvider).user?.role == UserRole.superAdmin;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _showAddLinkDialog,
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Add Link'),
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.category.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (widget.category.subtitle.isNotEmpty)
                          Text(
                            widget.category.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isAdmin)
                    TextButton.icon(
                      onPressed: _showAddLinkDialog,
                      icon: const Icon(Icons.add_link_rounded,
                          color: Color(0xFFF3D48B), size: 18),
                      label: const Text(
                        'Add Link',
                        style: TextStyle(color: Color(0xFFF3D48B)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<SkillVideo>>(
              key: ValueKey(
                  'skill_vids_${widget.category.categoryId}_$_reloadSeed'),
              future: repo.getSkillVideos(widget.category.categoryId),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final videos = snap.data ?? const [];
                if (videos.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _skillIconForKey(widget.category.iconKey),
                            size: 52,
                            color: AppColors.primarySage,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No classes added for ${widget.category.title} yet.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Long recorded sessions (2–4+ hours) & YouTube Live links added here will show thumbnails & durations and open directly in YouTube.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                          if (isAdmin) ...[
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _showAddLinkDialog,
                              icon: const Icon(Icons.add_link_rounded),
                              label: const Text('Add YouTube Link'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                  itemCount: videos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (_, i) {
                    final v = videos[i];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openYoutube(v.youtubeUrl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (v.thumbnailUrl.isNotEmpty)
                                    Image.network(
                                      v.thumbnailUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: const Color(0xFF0E2B1E),
                                        child: const Icon(
                                          Icons.play_circle_outline_rounded,
                                          color: Colors.white70,
                                          size: 54,
                                        ),
                                      ),
                                    )
                                  else
                                    Container(
                                      color: const Color(0xFF0E2B1E),
                                      child: const Icon(
                                        Icons.play_circle_outline_rounded,
                                        color: Colors.white70,
                                        size: 54,
                                      ),
                                    ),
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.65),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 34,
                                      ),
                                    ),
                                  ),
                                  if (v.isLive)
                                    Positioned(
                                      top: 10,
                                      left: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.unlistedRed,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          'LIVE',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (v.durationLabel.isNotEmpty)
                                    Positioned(
                                      right: 10,
                                      bottom: 10,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.8),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.schedule_rounded,
                                              color: Colors.white,
                                              size: 13,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              v.durationLabel,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          v.title,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.open_in_new_rounded,
                                              size: 14,
                                              color: AppColors.primarySage,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              v.isLive
                                                  ? 'Join Live Class on YouTube'
                                                  : 'Watch on YouTube${v.durationLabel.isNotEmpty ? ' • ${v.durationLabel}' : ''}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primarySage,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isAdmin)
                                    IconButton(
                                      tooltip: 'Delete Link',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppColors.unlistedRed,
                                      ),
                                      onPressed: () async {
                                        await repo.deleteSkillVideo(v.videoId);
                                        if (mounted) {
                                          setState(() => _reloadSeed++);
                                        }
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
