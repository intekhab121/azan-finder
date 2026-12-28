import 'package:flutter/widgets.dart';

class AppLocalizations {
  final Locale locale;
  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const supportedLocales = [
    Locale('en'),
    Locale('hi'),
    Locale('ur'),
  ];

  bool get isRtl => locale.languageCode == 'ur';

  String t(String key) {
    final lang = locale.languageCode;
    return _strings[lang]?[key] ?? _strings['en']![key] ?? key;
  }

  static const Map<String, Map<String, String>> _strings = {
    'en': {
      'appTitle': 'Smart Masjid Network',
      'navHome': 'Home',
      'navAcademic': 'Academic',
      'navExplore': 'Explore',
      'navMyMasjids': 'My Masjids',
      'navCommunity': 'Ummah',
      'navProfile': 'Profile',
      'verified': 'Verified',
      'notListed': 'Not Listed',
      'follow': 'Follow',
      'following': 'Following',
      'directions': 'Directions',
      'setActiveAlert': 'Set Active Alert',
      'activeAlertMosque': 'Active Prayer Alert Mosque',
      'onlyOneActiveHint': 'You can follow many mosques, but only 1 mosque generates prayer alarms.',
      'nextJamaat': 'Next Jamaat',
      'adhan': 'Adhan',
      'jamaat': 'Jamaat',
      'searchHint': 'Search mosque name or locality...',
      'nearbySearch': 'Nearby Masjid',
      'listView': 'List',
      'mapView': 'Map',
      'suggestMosque': 'Suggest This Mosque',
      'recentAnnouncements': 'Recent Announcements',
      'foundationsTitle': 'Organizations & Foundations',
      'quran': 'Quran',
      'hadithBook': 'Hadith Book',
      'createMasjid': 'Register a Masjid',
      'mosqueAdminDashboard': 'Mosque Admin Dashboard',
      'orgAdminDashboard': 'Organization Admin Dashboard',
      'superAdminDashboard': 'Super Admin Console',
      'language': 'Language',
      'timeFormat': 'Time Format',
      'signOut': 'Sign Out',
    },
    'hi': {
      'appTitle': 'स्मार्ट मस्जिद नेटवर्क',
      'navHome': 'होम',
      'navAcademic': 'अकादमिक',
      'navExplore': 'खोजें',
      'navMyMasjids': 'मेरी मस्जिदें',
      'navCommunity': 'उम्मत',
      'navProfile': 'प्रोफ़ाइल',
      'verified': 'सत्यापित',
      'notListed': 'सूचीबद्ध नहीं',
      'follow': 'फ़ॉलो करें',
      'following': 'फ़ॉलो कर रहे हैं',
      'directions': 'दिशा-निर्देश',
      'setActiveAlert': 'सक्रिय अलर्ट चुनें',
      'activeAlertMosque': 'सक्रिय नमाज़ अलर्ट मस्जिद',
      'onlyOneActiveHint': 'आप कई मस्जिदों को फ़ॉलो कर सकते हैं, लेकिन अलर्ट केवल 1 मस्जिद से मिलेगा।',
      'nextJamaat': 'अगली जमाअत',
      'adhan': 'अज़ान',
      'jamaat': 'जमाअत',
      'searchHint': 'मस्जिद का नाम या इलाका खोजें...',
      'nearbySearch': 'नज़दीकी मस्जिद',
      'listView': 'सूची',
      'mapView': 'मैप',
      'suggestMosque': 'इस मस्जिद का सुझाव दें',
      'recentAnnouncements': 'ताज़ा घोषणाएँ',
      'foundationsTitle': 'संस्थाएँ और फ़ाउंडेशन',
      'quran': 'क़ुरआन',
      'hadithBook': 'हदीस',
      'createMasjid': 'मस्जिद पंजीकृत करें',
      'mosqueAdminDashboard': 'मस्जिद एडमिन डैशबोर्ड',
      'orgAdminDashboard': 'संस्था एडमिन डैशबोर्ड',
      'superAdminDashboard': 'सुपर एडमिन कंसोल',
      'language': 'भाषा',
      'timeFormat': 'समय प्रारूप',
      'signOut': 'लॉग आउट',
    },
    'ur': {
      'appTitle': 'اسمارٹ مسجد نیٹ ورک',
      'navHome': 'ہوم',
      'navAcademic': 'تعلیمی',
      'navExplore': 'تلاش کریں',
      'navMyMasjids': 'میری مساجد',
      'navCommunity': 'امت',
      'navProfile': 'پروفائل',
      'verified': 'تصدیق شدہ',
      'notListed': 'غیر مندرج',
      'follow': 'فالو کریں',
      'following': 'فالو کیا ہوا',
      'directions': 'راستہ دیکھیں',
      'setActiveAlert': 'فعال الرٹ منتخب کریں',
      'activeAlertMosque': 'نماز الرٹ کی فعال مسجد',
      'onlyOneActiveHint': 'آپ کئی مساجد کو فالو کر سکتے ہیں، لیکن الرٹ صرف ایک مسجد سے آئے گا۔',
      'nextJamaat': 'اگلی جماعت',
      'adhan': 'اذان',
      'jamaat': 'جماعت',
      'searchHint': 'مسجد کا نام یا علاقہ تلاش کریں...',
      'nearbySearch': 'قریبی مسجد',
      'listView': 'فہرست',
      'mapView': 'نقشہ',
      'suggestMosque': 'اس مسجد کی تجویز دیں',
      'recentAnnouncements': 'تازہ اعلانات',
      'foundationsTitle': 'ادارے اور فاؤنڈیشنز',
      'quran': 'قرآن',
      'hadithBook': 'حدیث',
      'createMasjid': 'مسجد رجسٹر کریں',
      'mosqueAdminDashboard': 'مسجد ایڈمن ڈیش بورڈ',
      'orgAdminDashboard': 'ادارہ ایڈمن ڈیش بورڈ',
      'superAdminDashboard': 'سپر ایڈمن کنسول',
      'language': 'زبان',
      'timeFormat': 'وقت کا انداز',
      'signOut': 'لاگ آؤٹ',
    },
  };
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      ['en', 'hi', 'ur'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
