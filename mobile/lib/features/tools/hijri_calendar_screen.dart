import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';

class HijriDateInfo {
  final int year;
  final int month;
  final int day;

  const HijriDateInfo({
    required this.year,
    required this.month,
    required this.day,
  });

  static const List<String> monthNames = [
    'Muharram',
    'Safar',
    "Rabi' al-Awwal",
    "Rabi' al-Thani",
    'Jumada al-Awwal',
    'Jumada al-Thani',
    'Rajab',
    "Sha'ban",
    'Ramadan',
    'Shawwal',
    "Dhu al-Qi'dah",
    'Dhu al-Hijjah',
  ];

  String get monthName => monthNames[(month - 1).clamp(0, 11)];

  /// Kuwaiti tabular Hijri algorithm for offline Hijri calendar dates.
  static HijriDateInfo fromGregorian(DateTime date) {
    var d = date.day;
    var m = date.month;
    var y = date.year;
    if (m < 3) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    var b = 2 - a + (a / 4).floor();
    if (y < 1583) b = 0;
    final jd = (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        d +
        b -
        1524;

    final z = jd - 1948440 + 10632;
    final n = ((z - 1) / 10631).floor();
    var r = z - 10631 * n + 354;
    final j = ((10985 - r) / 5316).floor() * ((50 * r) / 17719).floor() +
        (r / 5670).floor() * ((43 * r) / 15238).floor();
    r = r -
        ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() -
        (j / 16).floor() * ((15238 * j) / 43).floor() +
        29;
    final hMonth = ((24 * r) / 709).floor();
    final hDay = r - ((709 * hMonth) / 24).floor();
    final hYear = 30 * n + j - 30;
    return HijriDateInfo(year: hYear, month: hMonth, day: hDay);
  }

  static int daysInMonth(int year, int month) {
    // Alternating 30/29 days + leap month 12 rule
    if (month.isOdd) return 30;
    if (month == 12 && ((11 * year + 14) % 30) < 11) return 30;
    return 29;
  }
}

class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late final HijriDateInfo _todayHijri;
  late int _viewYear;
  late int _viewMonth;

  @override
  void initState() {
    super.initState();
    _todayHijri = HijriDateInfo.fromGregorian(DateTime.now());
    _viewYear = _todayHijri.year;
    _viewMonth = _todayHijri.month;
  }

  void _prevMonth() {
    setState(() {
      if (_viewMonth == 1) {
        _viewMonth = 12;
        _viewYear--;
      } else {
        _viewMonth--;
      }
    });
  }

  void _nextMonth() {
    setState(() {
      if (_viewMonth == 12) {
        _viewMonth = 1;
        _viewYear++;
      } else {
        _viewMonth++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final totalDays = HijriDateInfo.daysInMonth(_viewYear, _viewMonth);
    final monthName = HijriDateInfo.monthNames[(_viewMonth - 1).clamp(0, 11)];
    final upcomingDates = [
      ('1st Ramadan', 'Beginning of Fasting Month', Icons.nightlight_round),
      ('27th Ramadan', 'Laylatul Qadr (Odd Nights)', Icons.auto_awesome),
      ('1st Shawwal', 'Eid-ul-Fitr', Icons.celebration_rounded),
      ('10th Dhu al-Hijjah', 'Eid-ul-Adha', Icons.mosque_rounded),
      ('10th Muharram', 'Day of Ashura', Icons.event_available_rounded),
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
                      'Hijri Calendar',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _viewYear = _todayHijri.year;
                      _viewMonth = _todayHijri.month;
                    }),
                    child: const Text(
                      'Today',
                      style: TextStyle(
                        color: Colors.white,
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: _prevMonth,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Text(
                            '$monthName $_viewYear',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          IconButton(
                            onPressed: _nextMonth,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _WeekdayLabel('Sun'),
                          _WeekdayLabel('Mon'),
                          _WeekdayLabel('Tue'),
                          _WeekdayLabel('Wed'),
                          _WeekdayLabel('Thu'),
                          _WeekdayLabel('Fri'),
                          _WeekdayLabel('Sat'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: totalDays,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                        ),
                        itemBuilder: (_, idx) {
                          final dayNum = idx + 1;
                          final isToday = _viewYear == _todayHijri.year &&
                              _viewMonth == _todayHijri.month &&
                              dayNum == _todayHijri.day;
                          return Container(
                            decoration: BoxDecoration(
                              color: isToday
                                  ? AppColors.primarySage
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$dayNum',
                              style: TextStyle(
                                fontWeight: isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isToday
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softMintTint,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: AppColors.primarySage,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Today: ${_todayHijri.day} ${_todayHijri.monthName} ${_todayHijri.year} AH',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDeep,
                              ),
                            ),
                            Text(
                              'Gregorian: ${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Key Islamic Dates',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                for (final item in upcomingDates)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(item.$3, color: AppColors.primarySage, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.$2,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          item.$1,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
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

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    );
  }
}
