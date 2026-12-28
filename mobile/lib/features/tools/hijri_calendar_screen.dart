import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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

  static int _gregorianToJd(int y, int m, int d) {
    if (m < 3) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    var b = 2 - a + (a / 4).floor();
    if (y < 1583) b = 0;
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        d +
        b -
        1524;
  }

  /// Kuwaiti tabular Hijri algorithm for accurate calendar mapping.
  static HijriDateInfo fromGregorian(DateTime date) {
    final jd = _gregorianToJd(date.year, date.month, date.day);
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

  /// Approximate Gregorian date matching tabular Hijri (hYear, hMonth, hDay).
  static DateTime toGregorian(int hYear, int hMonth, int hDay) {
    final jd = ((11 * hYear + 3) / 30).floor() +
        354 * hYear +
        30 * hMonth -
        ((hMonth - 1) / 2).floor() +
        hDay +
        1948440 -
        385;
    final l = jd + 68569;
    final n = (4 * l / 146097).floor();
    final l2 = l - ((146097 * n + 3) / 4).floor();
    final i = (4000 * (l2 + 1) / 1461001).floor();
    final l3 = l2 - ((1461 * i) / 4).floor() + 31;
    final j = (80 * l3 / 2447).floor();
    final day = l3 - ((2447 * j) / 80).floor();
    final l4 = (j / 11).floor();
    final month = j + 2 - 12 * l4;
    final year = 100 * (n - 49) + i + l4;
    return DateTime(year, month, day);
  }

  static int daysInMonth(int year, int month) {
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
  late final DateTime _today;
  late final HijriDateInfo _todayHijri;
  late int _gregYear;
  late int _gregMonth;
  late int _hijriYear;
  late int _hijriMonth;
  bool _islamicPrimary = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _todayHijri = HijriDateInfo.fromGregorian(_today);
    _gregYear = _today.year;
    _gregMonth = _today.month;
    _hijriYear = _todayHijri.year;
    _hijriMonth = _todayHijri.month;
  }

  void _prevMonth() {
    setState(() {
      if (_islamicPrimary) {
        if (_hijriMonth == 1) {
          _hijriMonth = 12;
          _hijriYear--;
        } else {
          _hijriMonth--;
        }
      } else {
        if (_gregMonth == 1) {
          _gregMonth = 12;
          _gregYear--;
        } else {
          _gregMonth--;
        }
      }
    });
  }

  void _nextMonth() {
    setState(() {
      if (_islamicPrimary) {
        if (_hijriMonth == 12) {
          _hijriMonth = 1;
          _hijriYear++;
        } else {
          _hijriMonth++;
        }
      } else {
        if (_gregMonth == 12) {
          _gregMonth = 1;
          _gregYear++;
        } else {
          _gregMonth++;
        }
      }
    });
  }

  void _shiftYear(int delta) {
    setState(() {
      if (_islamicPrimary) {
        _hijriYear += delta;
      } else {
        _gregYear += delta;
        _hijriYear += delta;
      }
    });
  }

  List<({String title, int hMonth, int hDay, DateTime date, int diffDays})>
      _festivalsForYear(int hYear) {
    const raw = [
      (title: 'Islamic New Year', m: 1, d: 1),
      (title: 'Ashura', m: 1, d: 10),
      (title: "Prophet's Birthday (Mawlid)", m: 3, d: 12),
      (title: 'Isra and Miraj', m: 7, d: 27),
      (title: "Shab-e-Barat (Mid Sha'ban)", m: 8, d: 15),
      (title: '1st Ramadan', m: 9, d: 1),
      (title: 'Laylatul Qadr', m: 9, d: 27),
      (title: 'Eid al-Fitr', m: 10, d: 1),
      (title: 'Hajj Begins', m: 12, d: 8),
      (title: 'Day of Arafah', m: 12, d: 9),
      (title: 'Eid al-Adha', m: 12, d: 10),
    ];

    return [
      for (final f in raw)
        () {
          final gDate = HijriDateInfo.toGregorian(hYear, f.m, f.d);
          final normalized = DateTime(gDate.year, gDate.month, gDate.day);
          final diff = normalized.difference(_today).inDays;
          return (
            title: f.title,
            hMonth: f.m,
            hDay: f.d,
            date: normalized,
            diffDays: diff,
          );
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    late String primaryHeader;
    late String secondaryHeader;
    late int leadingEmptyCells;
    late int totalCells;
    final cells = <({String mainText, String subText, bool isToday})>[];

    if (!_islamicPrimary) {
      final firstDay = DateTime(_gregYear, _gregMonth, 1);
      final daysInGreg = DateTime(_gregYear, _gregMonth + 1, 0).day;
      leadingEmptyCells = firstDay.weekday % 7; // Sunday = 0
      totalCells = leadingEmptyCells + daysInGreg;
      final firstH = HijriDateInfo.fromGregorian(firstDay);
      final lastH =
          HijriDateInfo.fromGregorian(DateTime(_gregYear, _gregMonth, daysInGreg));
      primaryHeader = DateFormat('MMMM, yyyy').format(firstDay);
      secondaryHeader = firstH.month == lastH.month
          ? '${firstH.monthName} ${firstH.year} AH'
          : '${firstH.monthName} – ${lastH.monthName}, ${lastH.year} AH';

      for (var d = 1; d <= daysInGreg; d++) {
        final cur = DateTime(_gregYear, _gregMonth, d);
        final h = HijriDateInfo.fromGregorian(cur);
        final isToday = cur.year == _today.year &&
            cur.month == _today.month &&
            cur.day == _today.day;
        cells.add((mainText: '$d', subText: '${h.day}', isToday: isToday));
      }
    } else {
      final daysInH = HijriDateInfo.daysInMonth(_hijriYear, _hijriMonth);
      final firstG = HijriDateInfo.toGregorian(_hijriYear, _hijriMonth, 1);
      final lastG = HijriDateInfo.toGregorian(_hijriYear, _hijriMonth, daysInH);
      leadingEmptyCells = firstG.weekday % 7;
      totalCells = leadingEmptyCells + daysInH;
      primaryHeader =
          '${HijriDateInfo.monthNames[_hijriMonth - 1]}, $_hijriYear AH';
      secondaryHeader = firstG.month == lastG.month
          ? DateFormat('MMMM yyyy').format(firstG)
          : '${DateFormat('MMM').format(firstG)} – ${DateFormat('MMM yyyy').format(lastG)}';

      for (var d = 1; d <= daysInH; d++) {
        final g = HijriDateInfo.toGregorian(_hijriYear, _hijriMonth, d);
        final isToday = _hijriYear == _todayHijri.year &&
            _hijriMonth == _todayHijri.month &&
            d == _todayHijri.day;
        cells.add((mainText: '$d', subText: '${g.day}', isToday: isToday));
      }
    }

    final displayHijriYear =
        _islamicPrimary ? _hijriYear : HijriDateInfo.fromGregorian(DateTime(_gregYear, _gregMonth, 15)).year;
    final festivals = _festivalsForYear(displayHijriYear);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 118,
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
                          primaryHeader,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          secondaryHeader,
                          style: const TextStyle(
                            color: Color(0xFFF3D48B),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _islamicPrimary = !_islamicPrimary),
                    icon: const Icon(Icons.swap_vert_rounded,
                        color: Colors.white, size: 18),
                    label: Text(
                      _islamicPrimary ? 'Gregorian' : 'Islamic',
                      style: const TextStyle(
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                // Dual Aligned Month Calendar Card
                Container(
                  padding: const EdgeInsets.all(14),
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
                          InkWell(
                            onTap: () => setState(() {
                              _gregYear = _today.year;
                              _gregMonth = _today.month;
                              _hijriYear = _todayHijri.year;
                              _hijriMonth = _todayHijri.month;
                            }),
                            child: Text(
                              '${_todayHijri.day} ${_todayHijri.monthName} ${_todayHijri.year} AH • Today',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primarySage,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _nextMonth,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.softMintTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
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
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: totalCells,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          childAspectRatio: 0.92,
                        ),
                        itemBuilder: (_, idx) {
                          if (idx < leadingEmptyCells) {
                            return const SizedBox.shrink();
                          }
                          final cell = cells[idx - leadingEmptyCells];
                          return Container(
                            decoration: BoxDecoration(
                              color: cell.isToday
                                  ? AppColors.primarySage
                                  : Colors.transparent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cell.mainText,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: cell.isToday
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: cell.isToday
                                        ? Colors.white
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  cell.subText,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: cell.isToday
                                        ? const Color(0xFFF3D48B)
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.primarySage,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Islamic Festivals ($displayHijriYear AH)',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < festivals.length; i++) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: festivals[i].diffDays >= 0
                                      ? AppColors.primarySage
                                      : AppColors.textSecondary
                                          .withValues(alpha: 0.45),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      festivals[i].title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${HijriDateInfo.monthNames[festivals[i].hMonth - 1]} ${festivals[i].hDay.toString().padLeft(2, '0')}, $displayHijriYear • ${DateFormat('d MMM yyyy').format(festivals[i].date)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: festivals[i].diffDays == 0
                                      ? AppColors.primarySage
                                      : (festivals[i].diffDays > 0
                                          ? AppColors.softContainer
                                          : AppColors.softMintTint),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  festivals[i].diffDays == 0
                                      ? 'Today!'
                                      : festivals[i].diffDays > 0
                                          ? '${festivals[i].diffDays}d left'
                                          : '${festivals[i].diffDays.abs()}d ago',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: festivals[i].diffDays == 0
                                        ? Colors.white
                                        : (festivals[i].diffDays > 0
                                            ? AppColors.primaryDeep
                                            : AppColors.textSecondary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < festivals.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: () => _shiftYear(-1),
                          icon: const Icon(Icons.chevron_left_rounded, size: 18),
                          label: Text('Year ${displayHijriYear - 1}'),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => _shiftYear(1),
                          label: Text('Year ${displayHijriYear + 1}'),
                          icon:
                              const Icon(Icons.chevron_right_rounded, size: 18),
                        ),
                      ],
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

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
