import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';

class AllahNameEntry {
  final int number;
  final String arabic;
  final String transliteration;
  final String meaning;

  const AllahNameEntry(
    this.number,
    this.arabic,
    this.transliteration,
    this.meaning,
  );
}

class NamesOfAllahScreen extends StatefulWidget {
  const NamesOfAllahScreen({super.key});

  @override
  State<NamesOfAllahScreen> createState() => _NamesOfAllahScreenState();
}

class _NamesOfAllahScreenState extends State<NamesOfAllahScreen> {
  int _index = 0;

  static const List<AllahNameEntry> _names = [
    AllahNameEntry(1, 'الرَّحْمَنُ', 'Ar-Rahman', 'The Entirely Merciful'),
    AllahNameEntry(2, 'الرَّحِيمُ', 'Ar-Rahim', 'The Especially Merciful'),
    AllahNameEntry(3, 'الْمَلِكُ', 'Al-Malik', 'The King & Owner of Dominion'),
    AllahNameEntry(4, 'الْقُدُّوسُ', 'Al-Quddus', 'The Pure & Most Holy'),
    AllahNameEntry(5, 'السَّلَامُ', 'As-Salam', 'The Perfection & Giver of Peace'),
    AllahNameEntry(6, 'الْمُؤْمِنُ', "Al-Mu'min", 'The Giver of Faith & Security'),
    AllahNameEntry(7, 'الْمُهَيْمِنُ', 'Al-Muhaymin', 'The Guardian & Witness'),
    AllahNameEntry(8, 'الْعَزِيزُ', 'Al-Aziz', 'The Almighty'),
    AllahNameEntry(9, 'الْجَبَّارُ', 'Al-Jabbar', 'The Compeller & Restorer'),
    AllahNameEntry(10, 'الْمُتَكَبِّرُ', 'Al-Mutakabbir', 'The Supreme & Majestic'),
    AllahNameEntry(11, 'الْخَالِقُ', 'Al-Khaliq', 'The Creator'),
    AllahNameEntry(12, 'الْبَارِئُ', "Al-Bari'", 'The Maker of Order'),
    AllahNameEntry(13, 'الْمُصَوِّرُ', 'Al-Musawwir', 'The Shaper of Beauty'),
    AllahNameEntry(14, 'الْغَفَّارُ', 'Al-Ghaffar', 'The Great Forgiver'),
    AllahNameEntry(15, 'الْقَهَّارُ', 'Al-Qahhar', 'The All-Prevailing One'),
    AllahNameEntry(16, 'الْوَهَّابُ', 'Al-Wahhab', 'The Supreme Bestower'),
    AllahNameEntry(17, 'الرَّزَّاقُ', 'Ar-Razzaq', 'The Total Provider'),
    AllahNameEntry(18, 'الْفَتَّاحُ', 'Al-Fattah', 'The Opener of All Doors'),
    AllahNameEntry(19, 'الْعَلِيمُ', 'Al-Alim', 'The All-Knowing'),
    AllahNameEntry(20, 'الْقَابِضُ', 'Al-Qabid', 'The Withholder'),
    AllahNameEntry(21, 'الْبَاسِطُ', 'Al-Basit', 'The Extender'),
    AllahNameEntry(22, 'الْخَافِضُ', 'Al-Khafid', 'The Reducer'),
    AllahNameEntry(23, 'الرَّافِعُ', "Ar-Rafi'", 'The Exalter'),
    AllahNameEntry(24, 'الْمُعِزُّ', "Al-Mu'izz", 'The Honourer-Bestower'),
    AllahNameEntry(25, 'الْمُذِلُّ', 'Al-Mudhill', 'The Humiliator of Tyrants'),
    AllahNameEntry(26, 'السَّمِيعُ', "As-Sami'", 'The All-Hearing'),
    AllahNameEntry(27, 'الْبَصِيرُ', 'Al-Basir', 'The All-Seeing'),
    AllahNameEntry(28, 'الْحَكَمُ', 'Al-Hakam', 'The Impartial Judge'),
    AllahNameEntry(29, 'الْعَدْلُ', 'Al-Adl', 'The Utterly Just'),
    AllahNameEntry(30, 'اللَّطِيفُ', 'Al-Latif', 'The Subtle & Most Gentle'),
    AllahNameEntry(31, 'الْخَبِيرُ', 'Al-Khabir', 'The All-Aware'),
    AllahNameEntry(32, 'الْحَلِيمُ', 'Al-Halim', 'The Most Forbearing'),
    AllahNameEntry(33, 'الْعَظِيمُ', 'Al-Azim', 'The Magnificent'),
    AllahNameEntry(34, 'الْغَفُورُ', 'Al-Ghafur', 'The Much-Forgiving'),
    AllahNameEntry(35, 'الشَّكُورُ', 'Ash-Shakur', 'The Most Appreciative'),
    AllahNameEntry(36, 'الْعَلِيُّ', 'Al-Aliyy', 'The Most High'),
    AllahNameEntry(37, 'الْكَبِيرُ', 'Al-Kabir', 'The Greatest'),
    AllahNameEntry(38, 'الْحَفِيظُ', 'Al-Hafiz', 'The Preserver'),
    AllahNameEntry(39, 'الْمُقِيتُ', 'Al-Muqit', 'The Sustainer'),
    AllahNameEntry(40, 'الْحَسِيبُ', 'Al-Hasib', 'The Reckoner'),
    AllahNameEntry(41, 'الْجَلِيلُ', 'Al-Jalil', 'The Majestic'),
    AllahNameEntry(42, 'الْكَرِيمُ', 'Al-Karim', 'The Most Generous'),
    AllahNameEntry(43, 'الرَّقِيبُ', 'Ar-Raqib', 'The Watchful'),
    AllahNameEntry(44, 'الْمُجِيبُ', 'Al-Mujib', 'The Responsive One'),
    AllahNameEntry(45, 'الْوَاسِعُ', "Al-Wasi'", 'The All-Encompassing'),
    AllahNameEntry(46, 'الْحَكِيمُ', 'Al-Hakim', 'The All-Wise'),
    AllahNameEntry(47, 'الْوَدُودُ', 'Al-Wadud', 'The Most Loving'),
    AllahNameEntry(48, 'الْمَجِيدُ', 'Al-Majid', 'The Glorious'),
    AllahNameEntry(49, 'الْبَاعِثُ', "Al-Ba'ith", 'The Resurrector'),
    AllahNameEntry(50, 'الشَّهِيدُ', 'Ash-Shahid', 'The Universal Witness'),
    AllahNameEntry(51, 'الْحَقُّ', 'Al-Haqq', 'The Absolute Truth'),
    AllahNameEntry(52, 'الْوَكِيلُ', 'Al-Wakil', 'The Disposer of Affairs'),
    AllahNameEntry(53, 'الْقَوِيُّ', 'Al-Qawiyy', 'The All-Strong'),
    AllahNameEntry(54, 'الْمَتِينُ', 'Al-Matin', 'The Firm & Steadfast'),
    AllahNameEntry(55, 'الْوَلِيُّ', 'Al-Waliyy', 'The Protecting Associate'),
    AllahNameEntry(56, 'الْحَمِيدُ', 'Al-Hamid', 'The Praiseworthy'),
    AllahNameEntry(57, 'الْمُحْصِي', 'Al-Muhsi', 'The Accounter'),
    AllahNameEntry(58, 'الْمُبْدِئُ', "Al-Mubdi'", 'The Originator'),
    AllahNameEntry(59, 'الْمُعِيدُ', "Al-Mu'id", 'The Restorer'),
    AllahNameEntry(60, 'الْمُحْيِي', 'Al-Muhyi', 'The Giver of Life'),
    AllahNameEntry(61, 'الْمُمِيتُ', 'Al-Mumit', 'The Creator of Death'),
    AllahNameEntry(62, 'الْحَيُّ', 'Al-Hayy', 'The Ever-Living'),
    AllahNameEntry(63, 'الْقَيُّومُ', 'Al-Qayyum', 'The Self-Subsisting Sustainer'),
    AllahNameEntry(64, 'الْوَاجِدُ', 'Al-Wajid', 'The Finder'),
    AllahNameEntry(65, 'الْمَاجِدُ', 'Al-Majid', 'The Illustrious & Noble'),
    AllahNameEntry(66, 'الْوَاحِدُ', 'Al-Wahid', 'The One & Unique'),
    AllahNameEntry(67, 'الْأَحَدُ', 'Al-Ahad', 'The Indivisible One'),
    AllahNameEntry(68, 'الصَّمَدُ', 'As-Samad', 'The Eternal Refuge'),
    AllahNameEntry(69, 'الْقَادِرُ', 'Al-Qadir', 'The Omnipotent'),
    AllahNameEntry(70, 'الْمُقْتَدِرُ', 'Al-Muqtadir', 'The Dominant One'),
    AllahNameEntry(71, 'الْمُقَدِّمُ', 'Al-Muqaddim', 'The Expediter'),
    AllahNameEntry(72, 'الْمُؤَخِّرُ', "Al-Mu'akhkhir", 'The Delayer'),
    AllahNameEntry(73, 'الْأَوَّلُ', 'Al-Awwal', 'The First'),
    AllahNameEntry(74, 'الْآخِرُ', 'Al-Akhir', 'The Last'),
    AllahNameEntry(75, 'الظَّاهِرُ', 'Az-Zahir', 'The Manifest'),
    AllahNameEntry(76, 'الْبَاطِنُ', 'Al-Batin', 'The Hidden One'),
    AllahNameEntry(77, 'الْوَالِي', 'Al-Wali', 'The Governor'),
    AllahNameEntry(78, 'الْمُتَعَالِي', "Al-Muta'ali", 'The Most Exalted'),
    AllahNameEntry(79, 'الْبَرُّ', 'Al-Barr', 'The Source of All Goodness'),
    AllahNameEntry(80, 'التَّوَّابُ', 'At-Tawwab', 'The Ever-Relenting Acceptor of Repentance'),
    AllahNameEntry(81, 'الْمُنْتَقِمُ', 'Al-Muntaqim', 'The Avenger'),
    AllahNameEntry(82, 'الْعَفُوُّ', "Al-'Afuww", 'The Pardoner'),
    AllahNameEntry(83, 'الرَّءُوفُ', "Ar-Ra'uf", 'The Most Kind'),
    AllahNameEntry(84, 'مَالِكُ الْمُلْكِ', 'Malik-ul-Mulk', 'Master of the Kingdom'),
    AllahNameEntry(85, 'ذُو الْجَلَالِ وَالْإِكْرَامِ', 'Dhul-Jalali wal-Ikram', 'Lord of Glory & Honour'),
    AllahNameEntry(86, 'الْمُقْسِطُ', 'Al-Muqsit', 'The Equitable'),
    AllahNameEntry(87, 'الْجَامِعُ', "Al-Jami'", 'The Gatherer'),
    AllahNameEntry(88, 'الْغَنِيُّ', 'Al-Ghaniyy', 'The Self-Sufficient'),
    AllahNameEntry(89, 'الْمُغْنِي', 'Al-Mughni', 'The Enricher'),
    AllahNameEntry(90, 'الْمَانِعُ', "Al-Mani'", 'The Withholder of Harm'),
    AllahNameEntry(91, 'الضَّارُّ', 'Ad-Darr', 'The Distresser'),
    AllahNameEntry(92, 'النَّافِعُ', "An-Nafi'", 'The Propitious Benefactor'),
    AllahNameEntry(93, 'النُّورُ', 'An-Nur', 'The Light'),
    AllahNameEntry(94, 'الْهَادِي', 'Al-Hadi', 'The Guide'),
    AllahNameEntry(95, 'الْبَدِيعُ', "Al-Badi'", 'The Incomparable Originator'),
    AllahNameEntry(96, 'الْبَاقِي', 'Al-Baqi', 'The Everlasting'),
    AllahNameEntry(97, 'الْوَارِثُ', 'Al-Warith', 'The Inheritor'),
    AllahNameEntry(98, 'الرَّشِيدُ', 'Ar-Rashid', 'The Guide to the Right Path'),
    AllahNameEntry(99, 'الصَّبُورُ', 'As-Sabur', 'The Patient One'),
  ];

  void _openAllNamesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 12),
            const Text(
              'All 99 Names of Allah',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                controller: ctrl,
                itemCount: _names.length,
                itemBuilder: (_, i) {
                  final entry = _names[i];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.softContainer,
                      child: Text(
                        '${entry.number}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                    title: Text(entry.transliteration),
                    subtitle: Text(entry.meaning),
                    trailing: Text(
                      entry.arabic,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontSize: 20,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                    onTap: () {
                      setState(() => _index = i);
                      Navigator.pop(ctx);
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
    final entry = _names[_index];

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
                      '99 Names of Allah',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Browse All 99',
                    onPressed: _openAllNamesSheet,
                    icon: const Icon(Icons.list_alt_rounded,
                        color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: [Color(0xFFFFFFFF), Color(0xFFE7F4EC)],
                      ),
                      border: Border.all(
                        color: const Color(0xFFD2AD4F),
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primarySage.withValues(alpha: 0.14),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${entry.number} / 99',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            entry.arabic,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    entry.meaning,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          entry.arabic,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontSize: 28,
                            color: AppColors.primaryDeep,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.transliteration,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.meaning,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: () => setState(() =>
                            _index = (_index - 1 + _names.length) % _names.length),
                        icon: const Icon(Icons.arrow_left_rounded, size: 32),
                      ),
                      const SizedBox(width: 24),
                      FilledButton.icon(
                        onPressed: _openAllNamesSheet,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primarySage,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 14,
                          ),
                        ),
                        icon: const Icon(Icons.grid_view_rounded, size: 18),
                        label: const Text('All 99 Names'),
                      ),
                      const SizedBox(width: 24),
                      IconButton.filledTonal(
                        onPressed: () =>
                            setState(() => _index = (_index + 1) % _names.length),
                        icon: const Icon(Icons.arrow_right_rounded, size: 32),
                      ),
                    ],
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
