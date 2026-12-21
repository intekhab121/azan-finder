/// Exact page index for the 614-page 15-line Mushaf extracted from
/// `al quran.pdf` (`p_001.jpg` .. `p_614.jpg`).
///
/// Mushaf page `1` = Cover (`القرآن الكريم`), `2` = Al-Fatihah, `3` = Al-Baqarah,
/// ..., `611` = An-Nas, `612..614` = Dua Khatm / Tajweed & Waqf notes.
class QuranSurahInfo {
  final int number;
  final String englishName;
  final String arabicName;
  final int verses;
  final int startPage;
  final int paraNumber;
  final String revelationType;

  const QuranSurahInfo({
    required this.number,
    required this.englishName,
    required this.arabicName,
    required this.verses,
    required this.startPage,
    required this.paraNumber,
    required this.revelationType,
  });
}

class QuranParaInfo {
  final int number;
  final String englishName;
  final String arabicName;
  final int startPage;
  final int endPage;

  const QuranParaInfo({
    required this.number,
    required this.englishName,
    required this.arabicName,
    required this.startPage,
    required this.endPage,
  });
}

class QuranIndexData {
  QuranIndexData._();

  static const int totalMushafPages = 614;
  static const int firstReadingPage = 2;
  static const int lastReadingPage = 611;

  static const String remoteBaseUrl =
      'https://raw.githubusercontent.com/intekhab121/azan-finder/main/quran_pages';

  static String pageFileName(int mushafPage) {
    final safe = mushafPage.clamp(1, totalMushafPages);
    return 'p_${safe.toString().padLeft(3, '0')}.jpg';
  }

  static String pageUrl(int mushafPage) =>
      '$remoteBaseUrl/${pageFileName(mushafPage)}';

  static QuranSurahInfo surahForPage(int mushafPage) {
    for (var i = surahs.length - 1; i >= 0; i--) {
      if (mushafPage >= surahs[i].startPage) {
        return surahs[i];
      }
    }
    return surahs.first;
  }

  static QuranParaInfo paraForPage(int mushafPage) {
    for (var i = paras.length - 1; i >= 0; i--) {
      if (mushafPage >= paras[i].startPage) {
        return paras[i];
      }
    }
    return paras.first;
  }

  static const List<QuranParaInfo> paras = [
    QuranParaInfo(number: 1, englishName: 'Alif Lam Mim', arabicName: 'الم', startPage: 2, endPage: 22),
    QuranParaInfo(number: 2, englishName: 'Sayaqul', arabicName: 'سَيَقُولُ', startPage: 23, endPage: 42),
    QuranParaInfo(number: 3, englishName: 'Tilkar Rusul', arabicName: 'تِلْكَ الرُّسُلُ', startPage: 43, endPage: 62),
    QuranParaInfo(number: 4, englishName: 'Lan Tanalu', arabicName: 'لَنْ تَنَالُوا', startPage: 63, endPage: 82),
    QuranParaInfo(number: 5, englishName: 'Wal Muhsanat', arabicName: 'وَالْمُحْصَنَاتُ', startPage: 83, endPage: 102),
    QuranParaInfo(number: 6, englishName: 'La Yuhibbullah', arabicName: 'لَا يُحِبُّ اللَّهُ', startPage: 103, endPage: 122),
    QuranParaInfo(number: 7, englishName: 'Wa Idha Samiu', arabicName: 'وَإِذَا سَمِعُوا', startPage: 123, endPage: 142),
    QuranParaInfo(number: 8, englishName: 'Wa Law Annana', arabicName: 'وَلَوْ أَنَّنَا', startPage: 143, endPage: 162),
    QuranParaInfo(number: 9, englishName: 'Qalal Mala', arabicName: 'قَالَ الْمَلَأُ', startPage: 163, endPage: 182),
    QuranParaInfo(number: 10, englishName: "Wa'lamu", arabicName: 'وَاعْلَمُوا', startPage: 183, endPage: 202),
    QuranParaInfo(number: 11, englishName: "Ya'tadhiruna", arabicName: 'يَعْتَذِرُونَ', startPage: 203, endPage: 222),
    QuranParaInfo(number: 12, englishName: 'Wa Ma Min Dabbah', arabicName: 'وَمَا مِنْ دَابَّةٍ', startPage: 223, endPage: 242),
    QuranParaInfo(number: 13, englishName: 'Wa Ma Ubarri-u', arabicName: 'وَمَا أُبَرِّئُ', startPage: 243, endPage: 262),
    QuranParaInfo(number: 14, englishName: 'Rubama', arabicName: 'رُبَمَا', startPage: 263, endPage: 282),
    QuranParaInfo(number: 15, englishName: 'Subhanalladhi', arabicName: 'سُبْحَانَ الَّذِي', startPage: 283, endPage: 302),
    QuranParaInfo(number: 16, englishName: 'Qala Alam', arabicName: 'قَالَ أَلَمْ', startPage: 303, endPage: 322),
    QuranParaInfo(number: 17, englishName: 'Iqtaraba', arabicName: 'اقْتَرَبَ', startPage: 323, endPage: 342),
    QuranParaInfo(number: 18, englishName: 'Qad Aflaha', arabicName: 'قَدْ أَفْلَحَ', startPage: 343, endPage: 362),
    QuranParaInfo(number: 19, englishName: 'Wa Qalalladhina', arabicName: 'وَقَالَ الَّذِينَ', startPage: 363, endPage: 382),
    QuranParaInfo(number: 20, englishName: 'Amman Khalaqa', arabicName: 'أَمَّنْ خَلَقَ', startPage: 383, endPage: 402),
    QuranParaInfo(number: 21, englishName: 'Utlu Ma Uhiya', arabicName: 'اتْلُ مَا أُوحِيَ', startPage: 403, endPage: 422),
    QuranParaInfo(number: 22, englishName: 'Wa Man Yaqnut', arabicName: 'وَمَنْ يَقْنُتْ', startPage: 423, endPage: 442),
    QuranParaInfo(number: 23, englishName: 'Wa Mali', arabicName: 'وَمَا لِيَ', startPage: 443, endPage: 462),
    QuranParaInfo(number: 24, englishName: 'Faman Azlamu', arabicName: 'فَمَنْ أَظْلَمُ', startPage: 463, endPage: 482),
    QuranParaInfo(number: 25, englishName: 'Ilayhi Yuraddu', arabicName: 'إِلَيْهِ يُرَدُّ', startPage: 483, endPage: 502),
    QuranParaInfo(number: 26, englishName: 'Ha Mim', arabicName: 'حم', startPage: 503, endPage: 522),
    QuranParaInfo(number: 27, englishName: 'Qala Fama Khatbukum', arabicName: 'قَالَ فَمَا خَطْبُكُمْ', startPage: 523, endPage: 542),
    QuranParaInfo(number: 28, englishName: 'Qad Samiallahu', arabicName: 'قَدْ سَمِعَ اللَّهُ', startPage: 543, endPage: 562),
    QuranParaInfo(number: 29, englishName: 'Tabarakalladhi', arabicName: 'تَبَارَكَ الَّذِي', startPage: 563, endPage: 586),
    QuranParaInfo(number: 30, englishName: 'Amma Yatasa-alun', arabicName: 'عَمَّ يَتَسَاءَلُونَ', startPage: 587, endPage: 614),
  ];

  static const List<QuranSurahInfo> surahs = [
    QuranSurahInfo(number: 1, englishName: 'Al-Fatihah', arabicName: 'سُورَةُ الْفَاتِحَة', verses: 7, startPage: 2, paraNumber: 1, revelationType: 'Meccan'),
    QuranSurahInfo(number: 2, englishName: 'Al-Baqarah', arabicName: 'سُورَةُ الْبَقَرَة', verses: 286, startPage: 3, paraNumber: 1, revelationType: 'Medinan'),
    QuranSurahInfo(number: 3, englishName: 'Aal-e-Imran', arabicName: 'سُورَةُ آلِ عِمْرَان', verses: 200, startPage: 51, paraNumber: 3, revelationType: 'Medinan'),
    QuranSurahInfo(number: 4, englishName: 'An-Nisa', arabicName: 'سُورَةُ النِّسَاء', verses: 176, startPage: 78, paraNumber: 4, revelationType: 'Medinan'),
    QuranSurahInfo(number: 5, englishName: "Al-Ma'idah", arabicName: 'سُورَةُ الْمَائِدَة', verses: 120, startPage: 107, paraNumber: 6, revelationType: 'Medinan'),
    QuranSurahInfo(number: 6, englishName: "Al-An'am", arabicName: 'سُورَةُ الْأَنْعَام', verses: 165, startPage: 129, paraNumber: 7, revelationType: 'Meccan'),
    QuranSurahInfo(number: 7, englishName: "Al-A'raf", arabicName: 'سُورَةُ الْأَعْرَاف', verses: 206, startPage: 152, paraNumber: 8, revelationType: 'Meccan'),
    QuranSurahInfo(number: 8, englishName: 'Al-Anfal', arabicName: 'سُورَةُ الْأَنْفَال', verses: 75, startPage: 178, paraNumber: 9, revelationType: 'Medinan'),
    QuranSurahInfo(number: 9, englishName: 'At-Tawbah', arabicName: 'سُورَةُ التَّوْبَة', verses: 129, startPage: 188, paraNumber: 10, revelationType: 'Medinan'),
    QuranSurahInfo(number: 10, englishName: 'Yunus', arabicName: 'سُورَةُ يُونُس', verses: 109, startPage: 209, paraNumber: 11, revelationType: 'Meccan'),
    QuranSurahInfo(number: 11, englishName: 'Hud', arabicName: 'سُورَةُ هُود', verses: 123, startPage: 222, paraNumber: 11, revelationType: 'Meccan'),
    QuranSurahInfo(number: 12, englishName: 'Yusuf', arabicName: 'سُورَةُ يُوسُف', verses: 111, startPage: 236, paraNumber: 12, revelationType: 'Meccan'),
    QuranSurahInfo(number: 13, englishName: "Ar-Ra'd", arabicName: 'سُورَةُ الرَّعْد', verses: 43, startPage: 250, paraNumber: 13, revelationType: 'Medinan'),
    QuranSurahInfo(number: 14, englishName: 'Ibrahim', arabicName: 'سُورَةُ إِبْرَاهِيم', verses: 52, startPage: 256, paraNumber: 13, revelationType: 'Meccan'),
    QuranSurahInfo(number: 15, englishName: 'Al-Hijr', arabicName: 'سُورَةُ الْحِجْر', verses: 99, startPage: 263, paraNumber: 14, revelationType: 'Meccan'),
    QuranSurahInfo(number: 16, englishName: 'An-Nahl', arabicName: 'سُورَةُ النَّحْل', verses: 128, startPage: 268, paraNumber: 14, revelationType: 'Meccan'),
    QuranSurahInfo(number: 17, englishName: 'Al-Isra', arabicName: 'سُورَةُ الْإِسْرَاء', verses: 111, startPage: 283, paraNumber: 15, revelationType: 'Meccan'),
    QuranSurahInfo(number: 18, englishName: 'Al-Kahf', arabicName: 'سُورَةُ الْكَهْف', verses: 110, startPage: 294, paraNumber: 15, revelationType: 'Meccan'),
    QuranSurahInfo(number: 19, englishName: 'Maryam', arabicName: 'سُورَةُ مَرْيَم', verses: 98, startPage: 306, paraNumber: 16, revelationType: 'Meccan'),
    QuranSurahInfo(number: 20, englishName: 'Ta-Ha', arabicName: 'سُورَةُ طه', verses: 135, startPage: 313, paraNumber: 16, revelationType: 'Meccan'),
    QuranSurahInfo(number: 21, englishName: 'Al-Anbiya', arabicName: 'سُورَةُ الْأَنْبِيَاء', verses: 112, startPage: 323, paraNumber: 17, revelationType: 'Meccan'),
    QuranSurahInfo(number: 22, englishName: 'Al-Hajj', arabicName: 'سُورَةُ الْحَجّ', verses: 78, startPage: 333, paraNumber: 17, revelationType: 'Medinan'),
    QuranSurahInfo(number: 23, englishName: "Al-Mu'minun", arabicName: 'سُورَةُ الْمُؤْمِنُون', verses: 118, startPage: 343, paraNumber: 18, revelationType: 'Meccan'),
    QuranSurahInfo(number: 24, englishName: 'An-Nur', arabicName: 'سُورَةُ النُّور', verses: 64, startPage: 351, paraNumber: 18, revelationType: 'Medinan'),
    QuranSurahInfo(number: 25, englishName: 'Al-Furqan', arabicName: 'سُورَةُ الْفُرْقَان', verses: 77, startPage: 360, paraNumber: 18, revelationType: 'Meccan'),
    QuranSurahInfo(number: 26, englishName: "Ash-Shu'ara", arabicName: 'سُورَةُ الشُّعَرَاء', verses: 227, startPage: 368, paraNumber: 19, revelationType: 'Meccan'),
    QuranSurahInfo(number: 27, englishName: 'An-Naml', arabicName: 'سُورَةُ النَّمْل', verses: 93, startPage: 378, paraNumber: 19, revelationType: 'Meccan'),
    QuranSurahInfo(number: 28, englishName: 'Al-Qasas', arabicName: 'سُورَةُ الْقَصَص', verses: 88, startPage: 386, paraNumber: 20, revelationType: 'Meccan'),
    QuranSurahInfo(number: 29, englishName: 'Al-Ankabut', arabicName: 'سُورَةُ الْعَنْكَبُوت', verses: 69, startPage: 397, paraNumber: 20, revelationType: 'Meccan'),
    QuranSurahInfo(number: 30, englishName: 'Ar-Rum', arabicName: 'سُورَةُ الرُّوم', verses: 60, startPage: 405, paraNumber: 21, revelationType: 'Meccan'),
    QuranSurahInfo(number: 31, englishName: 'Luqman', arabicName: 'سُورَةُ لُقْمَان', verses: 34, startPage: 412, paraNumber: 21, revelationType: 'Meccan'),
    QuranSurahInfo(number: 32, englishName: 'As-Sajdah', arabicName: 'سُورَةُ السَّجْدَة', verses: 30, startPage: 416, paraNumber: 21, revelationType: 'Meccan'),
    QuranSurahInfo(number: 33, englishName: 'Al-Ahzab', arabicName: 'سُورَةُ الْأَحْزَاب', verses: 73, startPage: 419, paraNumber: 21, revelationType: 'Medinan'),
    QuranSurahInfo(number: 34, englishName: 'Saba', arabicName: 'سُورَةُ سَبَأ', verses: 54, startPage: 429, paraNumber: 22, revelationType: 'Meccan'),
    QuranSurahInfo(number: 35, englishName: 'Fatir', arabicName: 'سُورَةُ فَاطِر', verses: 45, startPage: 435, paraNumber: 22, revelationType: 'Meccan'),
    QuranSurahInfo(number: 36, englishName: 'Ya-Sin', arabicName: 'سُورَةُ يس', verses: 83, startPage: 441, paraNumber: 22, revelationType: 'Meccan'),
    QuranSurahInfo(number: 37, englishName: 'As-Saffat', arabicName: 'سُورَةُ الصَّافَّات', verses: 182, startPage: 447, paraNumber: 23, revelationType: 'Meccan'),
    QuranSurahInfo(number: 38, englishName: 'Sad', arabicName: 'سُورَةُ ص', verses: 88, startPage: 454, paraNumber: 23, revelationType: 'Meccan'),
    QuranSurahInfo(number: 39, englishName: 'Az-Zumar', arabicName: 'سُورَةُ الزُّمَر', verses: 75, startPage: 459, paraNumber: 23, revelationType: 'Meccan'),
    QuranSurahInfo(number: 40, englishName: 'Ghafir', arabicName: 'سُورَةُ غَافِر', verses: 85, startPage: 468, paraNumber: 24, revelationType: 'Meccan'),
    QuranSurahInfo(number: 41, englishName: 'Fussilat', arabicName: 'سُورَةُ فُصِّلَت', verses: 54, startPage: 478, paraNumber: 24, revelationType: 'Meccan'),
    QuranSurahInfo(number: 42, englishName: 'Ash-Shura', arabicName: 'سُورَةُ الشُّورَى', verses: 53, startPage: 484, paraNumber: 25, revelationType: 'Meccan'),
    QuranSurahInfo(number: 43, englishName: 'Az-Zukhruf', arabicName: 'سُورَةُ الزُّخْرُف', verses: 89, startPage: 490, paraNumber: 25, revelationType: 'Meccan'),
    QuranSurahInfo(number: 44, englishName: 'Ad-Dukhan', arabicName: 'سُورَةُ الدُّخَان', verses: 59, startPage: 497, paraNumber: 25, revelationType: 'Meccan'),
    QuranSurahInfo(number: 45, englishName: 'Al-Jathiyah', arabicName: 'سُورَةُ الْجَاثِيَة', verses: 37, startPage: 500, paraNumber: 25, revelationType: 'Meccan'),
    QuranSurahInfo(number: 46, englishName: 'Al-Ahqaf', arabicName: 'سُورَةُ الْأَحْقَاف', verses: 35, startPage: 503, paraNumber: 26, revelationType: 'Meccan'),
    QuranSurahInfo(number: 47, englishName: 'Muhammad', arabicName: 'سُورَةُ مُحَمَّد', verses: 38, startPage: 508, paraNumber: 26, revelationType: 'Medinan'),
    QuranSurahInfo(number: 48, englishName: 'Al-Fath', arabicName: 'سُورَةُ الْفَتْح', verses: 29, startPage: 512, paraNumber: 26, revelationType: 'Medinan'),
    QuranSurahInfo(number: 49, englishName: 'Al-Hujurat', arabicName: 'سُورَةُ الْحُجُرَات', verses: 18, startPage: 516, paraNumber: 26, revelationType: 'Medinan'),
    QuranSurahInfo(number: 50, englishName: 'Qaf', arabicName: 'سُورَةُ ق', verses: 45, startPage: 519, paraNumber: 26, revelationType: 'Meccan'),
    QuranSurahInfo(number: 51, englishName: 'Adh-Dhariyat', arabicName: 'سُورَةُ الذَّارِيَات', verses: 60, startPage: 521, paraNumber: 26, revelationType: 'Meccan'),
    QuranSurahInfo(number: 52, englishName: 'At-Tur', arabicName: 'سُورَةُ الطُّور', verses: 49, startPage: 524, paraNumber: 27, revelationType: 'Meccan'),
    QuranSurahInfo(number: 53, englishName: 'An-Najm', arabicName: 'سُورَةُ النَّجْم', verses: 62, startPage: 527, paraNumber: 27, revelationType: 'Meccan'),
    QuranSurahInfo(number: 54, englishName: 'Al-Qamar', arabicName: 'سُورَةُ الْقَمَر', verses: 55, startPage: 529, paraNumber: 27, revelationType: 'Meccan'),
    QuranSurahInfo(number: 55, englishName: 'Ar-Rahman', arabicName: 'سُورَةُ الرَّحْمَن', verses: 78, startPage: 532, paraNumber: 27, revelationType: 'Medinan'),
    QuranSurahInfo(number: 56, englishName: "Al-Waqi'ah", arabicName: 'سُورَةُ الْوَاقِعَة', verses: 96, startPage: 535, paraNumber: 27, revelationType: 'Meccan'),
    QuranSurahInfo(number: 57, englishName: 'Al-Hadid', arabicName: 'سُورَةُ الْحَدِيد', verses: 29, startPage: 538, paraNumber: 27, revelationType: 'Medinan'),
    QuranSurahInfo(number: 58, englishName: 'Al-Mujadila', arabicName: 'سُورَةُ الْمُجَادَلَة', verses: 22, startPage: 543, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 59, englishName: 'Al-Hashr', arabicName: 'سُورَةُ الْحَشْر', verses: 24, startPage: 546, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 60, englishName: 'Al-Mumtahanah', arabicName: 'سُورَةُ الْمُمْتَحَنَة', verses: 13, startPage: 550, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 61, englishName: 'As-Saf', arabicName: 'سُورَةُ الصَّفّ', verses: 14, startPage: 552, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 62, englishName: "Al-Jumu'ah", arabicName: 'سُورَةُ الْجُمُعَة', verses: 11, startPage: 554, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 63, englishName: 'Al-Munafiqun', arabicName: 'سُورَةُ الْمُنَافِقُون', verses: 11, startPage: 555, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 64, englishName: 'At-Taghabun', arabicName: 'سُورَةُ التَّغَابُن', verses: 18, startPage: 557, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 65, englishName: 'At-Talaq', arabicName: 'سُورَةُ الطَّلَاق', verses: 12, startPage: 559, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 66, englishName: 'At-Tahrim', arabicName: 'سُورَةُ التَّحْرِيم', verses: 12, startPage: 561, paraNumber: 28, revelationType: 'Medinan'),
    QuranSurahInfo(number: 67, englishName: 'Al-Mulk', arabicName: 'سُورَةُ الْمُلْك', verses: 30, startPage: 563, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 68, englishName: 'Al-Qalam', arabicName: 'سُورَةُ الْقَلَم', verses: 52, startPage: 565, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 69, englishName: 'Al-Haqqah', arabicName: 'سُورَةُ الْحَاقَّة', verses: 52, startPage: 568, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 70, englishName: "Al-Ma'arij", arabicName: 'سُورَةُ الْمَعَارِج', verses: 44, startPage: 570, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 71, englishName: 'Nuh', arabicName: 'سُورَةُ نُوح', verses: 28, startPage: 572, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 72, englishName: 'Al-Jinn', arabicName: 'سُورَةُ الْجِنّ', verses: 28, startPage: 574, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 73, englishName: 'Al-Muzzammil', arabicName: 'سُورَةُ الْمُزَّمِّل', verses: 20, startPage: 577, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 74, englishName: 'Al-Muddaththir', arabicName: 'سُورَةُ الْمُدَّثِّر', verses: 56, startPage: 579, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 75, englishName: 'Al-Qiyamah', arabicName: 'سُورَةُ الْقِيَامَة', verses: 40, startPage: 581, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 76, englishName: 'Al-Insan', arabicName: 'سُورَةُ الْإِنْسَان', verses: 31, startPage: 583, paraNumber: 29, revelationType: 'Medinan'),
    QuranSurahInfo(number: 77, englishName: 'Al-Mursalat', arabicName: 'سُورَةُ الْمُرْسَلَات', verses: 50, startPage: 585, paraNumber: 29, revelationType: 'Meccan'),
    QuranSurahInfo(number: 78, englishName: 'An-Naba', arabicName: 'سُورَةُ النَّبَأ', verses: 40, startPage: 587, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 79, englishName: "An-Nazi'at", arabicName: 'سُورَةُ النَّازِعَات', verses: 46, startPage: 588, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 80, englishName: 'Abasa', arabicName: 'سُورَةُ عَبَسَ', verses: 42, startPage: 590, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 81, englishName: 'At-Takwir', arabicName: 'سُورَةُ التَّكْوِير', verses: 29, startPage: 591, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 82, englishName: 'Al-Infitar', arabicName: 'سُورَةُ الْإِنْفِطَار', verses: 19, startPage: 592, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 83, englishName: 'Al-Mutaffifin', arabicName: 'سُورَةُ الْمُطَفِّفِين', verses: 36, startPage: 593, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 84, englishName: 'Al-Inshiqaq', arabicName: 'سُورَةُ الْإِنْشِقَاق', verses: 25, startPage: 595, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 85, englishName: 'Al-Buruj', arabicName: 'سُورَةُ الْبُرُوج', verses: 22, startPage: 596, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 86, englishName: 'At-Tariq', arabicName: 'سُورَةُ الطَّارِق', verses: 17, startPage: 597, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 87, englishName: "Al-A'la", arabicName: 'سُورَةُ الْأَعْلَى', verses: 19, startPage: 598, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 88, englishName: 'Al-Ghashiyah', arabicName: 'سُورَةُ الْغَاشِيَة', verses: 26, startPage: 598, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 89, englishName: 'Al-Fajr', arabicName: 'سُورَةُ الْفَجْر', verses: 30, startPage: 599, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 90, englishName: 'Al-Balad', arabicName: 'سُورَةُ الْبَلَد', verses: 20, startPage: 601, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 91, englishName: 'Ash-Shams', arabicName: 'سُورَةُ الشَّمْس', verses: 15, startPage: 601, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 92, englishName: 'Al-Layl', arabicName: 'سُورَةُ اللَّيْل', verses: 21, startPage: 602, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 93, englishName: 'Ad-Duha', arabicName: 'سُورَةُ الضُّحَى', verses: 11, startPage: 603, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 94, englishName: 'Ash-Sharh', arabicName: 'سُورَةُ الشَّرْح', verses: 8, startPage: 603, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 95, englishName: 'At-Tin', arabicName: 'سُورَةُ التِّين', verses: 8, startPage: 604, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 96, englishName: 'Al-Alaq', arabicName: 'سُورَةُ الْعَلَق', verses: 19, startPage: 604, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 97, englishName: 'Al-Qadr', arabicName: 'سُورَةُ الْقَدْر', verses: 5, startPage: 605, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 98, englishName: 'Al-Bayyinah', arabicName: 'سُورَةُ الْبَيِّنَة', verses: 8, startPage: 605, paraNumber: 30, revelationType: 'Medinan'),
    QuranSurahInfo(number: 99, englishName: 'Az-Zalzalah', arabicName: 'سُورَةُ الزَّلْزَلَة', verses: 8, startPage: 606, paraNumber: 30, revelationType: 'Medinan'),
    QuranSurahInfo(number: 100, englishName: 'Al-Adiyat', arabicName: 'سُورَةُ الْعَادِيَات', verses: 11, startPage: 606, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 101, englishName: "Al-Qari'ah", arabicName: 'سُورَةُ الْقَارِعَة', verses: 11, startPage: 607, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 102, englishName: 'At-Takathur', arabicName: 'سُورَةُ التَّكَاثُر', verses: 8, startPage: 607, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 103, englishName: 'Al-Asr', arabicName: 'سُورَةُ الْعَصْر', verses: 3, startPage: 608, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 104, englishName: 'Al-Humazah', arabicName: 'سُورَةُ الْهُمَزَة', verses: 9, startPage: 608, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 105, englishName: 'Al-Fil', arabicName: 'سُورَةُ الْفِيل', verses: 5, startPage: 608, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 106, englishName: 'Quraish', arabicName: 'سُورَةُ قُرَيْش', verses: 4, startPage: 609, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 107, englishName: "Al-Ma'un", arabicName: 'سُورَةُ الْمَاعُون', verses: 7, startPage: 609, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 108, englishName: 'Al-Kawthar', arabicName: 'سُورَةُ الْكَوْثَر', verses: 3, startPage: 609, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 109, englishName: 'Al-Kafirun', arabicName: 'سُورَةُ الْكَافِرُون', verses: 6, startPage: 609, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 110, englishName: 'An-Nasr', arabicName: 'سُورَةُ النَّصْر', verses: 3, startPage: 610, paraNumber: 30, revelationType: 'Medinan'),
    QuranSurahInfo(number: 111, englishName: 'Al-Masad', arabicName: 'سُورَةُ الْمَسَد', verses: 5, startPage: 610, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 112, englishName: 'Al-Ikhlas', arabicName: 'سُورَةُ الْإِخْلَاص', verses: 4, startPage: 610, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 113, englishName: 'Al-Falaq', arabicName: 'سُورَةُ الْفَلَق', verses: 5, startPage: 611, paraNumber: 30, revelationType: 'Meccan'),
    QuranSurahInfo(number: 114, englishName: 'An-Nas', arabicName: 'سُورَةُ النَّاس', verses: 6, startPage: 611, paraNumber: 30, revelationType: 'Meccan'),
  ];
}
