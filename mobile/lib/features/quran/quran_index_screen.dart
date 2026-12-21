import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';
import 'quran_index_data.dart';
import 'quran_reader_screen.dart';

class QuranIndexScreen extends StatefulWidget {
  final int initialTab; // 0 = Surah List (114), 1 = Para Index (30)

  const QuranIndexScreen({super.key, this.initialTab = 0});

  @override
  State<QuranIndexScreen> createState() => _QuranIndexScreenState();
}

class _QuranIndexScreenState extends State<QuranIndexScreen> {
  late int _tab;
  final _searchCtrl = TextEditingController();
  final _jumpCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _jumpCtrl.dispose();
    super.dispose();
  }

  void _openPage(int page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => QuranReaderScreen(initialPage: page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filteredSurahs = QuranIndexData.surahs.where((s) {
      if (q.isEmpty) return true;
      return s.englishName.toLowerCase().contains(q) ||
          s.arabicName.contains(q) ||
          '${s.number}' == q;
    }).toList();

    final filteredParas = QuranIndexData.paras.where((p) {
      if (q.isEmpty) return true;
      return p.englishName.toLowerCase().contains(q) ||
          p.arabicName.contains(q) ||
          '${p.number}' == q ||
          'para ${p.number}'.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 118,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Expanded(
                        child: Text(
                          _tab == 0 ? 'Surah Index' : 'Para Index',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: _tab == 0
                            ? 'Search Surah name or number...'
                            : 'Search Para name or number (1-30)...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('114 Surahs')),
                      ButtonSegment(value: 1, label: Text('30 Paras')),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 0
                ? ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: filteredSurahs.length,
                    itemBuilder: (_, i) {
                      final s = filteredSurahs[i];
                      return _IndexRowCard(
                        number: s.number,
                        arabicTitle: s.arabicName,
                        englishTitle: s.englishName,
                        subtitle:
                            '${s.verses} Verses • Para ${s.paraNumber} • Page ${s.startPage}',
                        onRead: () => _openPage(s.startPage),
                      );
                    },
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: filteredParas.length,
                    itemBuilder: (_, i) {
                      final p = filteredParas[i];
                      return _IndexRowCard(
                        number: p.number,
                        arabicTitle: p.arabicName,
                        englishTitle: 'Para ${p.number}: ${p.englishName}',
                        subtitle: 'Pages ${p.startPage} – ${p.endPage}',
                        onRead: () => _openPage(p.startPage),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.softBorder)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: AppColors.primarySage),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _tab == 0
                          ? 'Total Surahs: 114'
                          : 'Total Paras: 30',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 86,
                    height: 38,
                    child: TextField(
                      controller: _jumpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        hintText: _tab == 0 ? 'Page' : 'Para',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primarySage,
                    ),
                    onPressed: () {
                      final numVal = int.tryParse(_jumpCtrl.text.trim());
                      if (numVal == null) return;
                      if (_tab == 0) {
                        _openPage(numVal);
                      } else {
                        final para = QuranIndexData.paras
                            .where((p) => p.number == numVal)
                            .firstOrNull;
                        if (para != null) _openPage(para.startPage);
                      }
                    },
                    icon: const Icon(Icons.arrow_forward_rounded,
                        color: Colors.white),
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

class _IndexRowCard extends StatelessWidget {
  final int number;
  final String arabicTitle;
  final String englishTitle;
  final String subtitle;
  final VoidCallback onRead;

  const _IndexRowCard({
    required this.number,
    required this.arabicTitle,
    required this.englishTitle,
    required this.subtitle,
    required this.onRead,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.softBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.primarySage,
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arabicTitle,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDeep,
                  ),
                ),
                Text(
                  englishTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AppColors.textPrimary,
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
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onRead,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primarySage,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Read', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(width: 4),
                Icon(Icons.play_arrow_rounded, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
