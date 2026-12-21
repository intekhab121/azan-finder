import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';

class _DhikrPreset {
  final String arabic;
  final String transliteration;
  final String meaning;
  final int defaultTarget;

  const _DhikrPreset({
    required this.arabic,
    required this.transliteration,
    required this.meaning,
    this.defaultTarget = 33,
  });
}

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const List<_DhikrPreset> _presets = [
    _DhikrPreset(
      arabic: 'سُبْحَانَ اللَّهِ',
      transliteration: 'Subhan Allah',
      meaning: 'Glory be to Allah',
      defaultTarget: 33,
    ),
    _DhikrPreset(
      arabic: 'الْحَمْدُ لِلَّهِ',
      transliteration: 'Alhamdulillah',
      meaning: 'All praise belongs to Allah',
      defaultTarget: 33,
    ),
    _DhikrPreset(
      arabic: 'اللَّهُ أَكْبَرُ',
      transliteration: 'Allahu Akbar',
      meaning: 'Allah is the Greatest',
      defaultTarget: 34,
    ),
    _DhikrPreset(
      arabic: 'أَسْتَغْفِرُ اللَّهَ',
      transliteration: 'Astaghfirullah',
      meaning: 'I seek forgiveness from Allah',
      defaultTarget: 99,
    ),
    _DhikrPreset(
      arabic: 'لَا إِلَهَ إِلَّا اللَّهُ',
      transliteration: 'La ilaha illallah',
      meaning: 'There is no deity worthy of worship except Allah',
      defaultTarget: 100,
    ),
  ];

  int _presetIndex = 0;
  int _count = 0;
  int _target = 99;
  int _lifetimeTotal = 0;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _count = prefs.getInt('tasbih_count') ?? 0;
        _target = prefs.getInt('tasbih_target') ?? 99;
        _lifetimeTotal = prefs.getInt('tasbih_total') ?? 0;
        _presetIndex = (prefs.getInt('tasbih_preset') ?? 0)
            .clamp(0, _presets.length - 1);
      });
    } catch (_) {}
  }

  Future<void> _savePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tasbih_count', _count);
      await prefs.setInt('tasbih_target', _target);
      await prefs.setInt('tasbih_total', _lifetimeTotal);
      await prefs.setInt('tasbih_preset', _presetIndex);
    } catch (_) {}
  }

  void _increment() {
    HapticFeedback.lightImpact();
    setState(() {
      _count = _count >= _target ? 1 : _count + 1;
      _lifetimeTotal++;
    });
    if (_count == _target) {
      HapticFeedback.mediumImpact();
    }
    _savePrefs();
  }

  void _resetCurrent() {
    setState(() => _count = 0);
    _savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    final dhikr = _presets[_presetIndex];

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
                      'Digital Tasbih',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Reset Counter',
                    onPressed: _resetCurrent,
                    icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          dhikr.arabic,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          dhikr.transliteration,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dhikr.meaning,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < _presets.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(_presets[i].transliteration),
                              selected: _presetIndex == i,
                              onSelected: (_) {
                                setState(() {
                                  _presetIndex = i;
                                  _count = 0;
                                  _target = _presets[i].defaultTarget;
                                });
                                _savePrefs();
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$_count / $_target',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Total Dhikr: $_lifetimeTotal',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 33, label: Text('33')),
                          ButtonSegment(value: 99, label: Text('99')),
                          ButtonSegment(value: 100, label: Text('100')),
                        ],
                        selected: {_target},
                        onSelectionChanged: (s) {
                          setState(() => _target = s.first);
                          _savePrefs();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 68,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _TasbihBeadsArcPainter(
                        progress: (_count / _target).clamp(0.0, 1.0),
                        beadCount: 15,
                        stepOffset: _count % 15,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _increment,
                    onHorizontalDragEnd: (_) => _increment(),
                    onVerticalDragEnd: (_) => _increment(),
                    child: Container(
                      width: 148,
                      height: 148,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE7F5ED), Color(0xFFCCE7D7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: AppColors.primarySage.withValues(alpha: 0.35),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                AppColors.primarySage.withValues(alpha: 0.14),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.fingerprint_rounded,
                            size: 56,
                            color: AppColors.primarySage,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Tap or Swipe\nto Count',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TasbihBeadsArcPainter extends CustomPainter {
  final double progress;
  final int beadCount;
  final int stepOffset;

  _TasbihBeadsArcPainter({
    required this.progress,
    required this.beadCount,
    required this.stepOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cordPaint = Paint()
      ..color = const Color(0xFF8C5B32).withValues(alpha: 0.45)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(0, size.height * 0.85)
      ..quadraticBezierTo(
        size.width * 0.5,
        -size.height * 0.25,
        size.width,
        size.height * 0.85,
      );
    canvas.drawPath(path, cordPaint);

    for (var i = 0; i < beadCount; i++) {
      final t = (i + 0.5) / beadCount;
      final x = t * size.width;
      final inv = 1 - t;
      final y = inv * inv * (size.height * 0.85) +
          2 * inv * t * (-size.height * 0.25) +
          t * t * (size.height * 0.85);
      final isHighlighted = i <= (progress * beadCount).floor() && progress > 0;
      final radius = (i == stepOffset) ? 11.0 : 9.0;
      final beadPaint = Paint()
        ..color = isHighlighted
            ? AppColors.primarySage
            : const Color(0xFF9E5A28);
      canvas.drawCircle(Offset(x, y), radius, beadPaint);
      canvas.drawCircle(
        Offset(x - 2.5, y - 2.5),
        2.5,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TasbihBeadsArcPainter old) =>
      old.progress != progress || old.stepOffset != stepOffset;
}
