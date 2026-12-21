import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';

class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});

  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends ConsumerState<TasbihScreen>
    with SingleTickerProviderStateMixin {
  static const _soundChannel = MethodChannel('com.smartmasjid/tasbih_sound');

  late final PageController _duaPageCtrl;
  late final AnimationController _beadAnimCtrl;
  int _count = 0;
  int _target = 99;
  int _lifetimeTotal = 0;
  bool _soundEnabled = true;

  @override
  void initState() {
    super.initState();
    _duaPageCtrl = PageController(viewportFraction: 0.84);
    _beadAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 190),
    );
    _loadPrefs();
  }

  @override
  void dispose() {
    _duaPageCtrl.dispose();
    _beadAnimCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _count = prefs.getInt('tasbih_count') ?? 0;
        _target = prefs.getInt('tasbih_target') ?? 99;
        _lifetimeTotal = prefs.getInt('tasbih_total') ?? 0;
        _soundEnabled = prefs.getBool('tasbih_sound') ?? true;
      });
    } catch (_) {}
  }

  Future<void> _savePrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tasbih_count', _count);
      await prefs.setInt('tasbih_target', _target);
      await prefs.setInt('tasbih_total', _lifetimeTotal);
      await prefs.setBool('tasbih_sound', _soundEnabled);
    } catch (_) {}
  }

  void _increment() {
    HapticFeedback.lightImpact();
    if (_soundEnabled) {
      _soundChannel.invokeMethod('playBeadTick').catchError((_) {});
    }
    _beadAnimCtrl.forward(from: 0);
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

  void _editTargetDialog() {
    final ctrl = TextEditingController(text: '$_target');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Tasbih Target'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final preset in [33, 99, 100, 300])
                  ChoiceChip(
                    label: Text('$preset'),
                    selected: _target == preset,
                    onSelected: (_) => ctrl.text = '$preset',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Custom Count'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              if (val != null && val > 0) {
                setState(() {
                  _target = val;
                  if (_count > _target) _count = 0;
                });
                _savePrefs();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddDuaDialog() async {
    final arabicCtrl = TextEditingController();
    final translitCtrl = TextEditingController();
    final meaningCtrl = TextEditingController();
    final refCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Dua / Dhikr (Admin)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: arabicCtrl,
                textDirection: TextDirection.rtl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Arabic Dua *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: translitCtrl,
                decoration:
                    const InputDecoration(labelText: 'Transliteration'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: meaningCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Meaning *'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(
                    labelText: 'Reference (e.g. Quran [7:89])'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (arabicCtrl.text.trim().isEmpty ||
                  meaningCtrl.text.trim().isEmpty) {
                return;
              }
              await ref.read(repositoryProvider).upsertTasbihDua(
                    TasbihDua(
                      duaId: const Uuid().v4(),
                      arabicText: arabicCtrl.text.trim(),
                      transliteration: translitCtrl.text.trim(),
                      meaning: meaningCtrl.text.trim(),
                      referenceCode: refCtrl.text.trim(),
                      sortOrder: DateTime.now().millisecondsSinceEpoch ~/ 1000,
                    ),
                  );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Save Dua'),
          ),
        ],
      ),
    );
    if (saved == true) ref.invalidate(tasbihDuasProvider);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final isAdmin = session.user?.role == UserRole.superAdmin;
    final duasAsync = ref.watch(tasbihDuasProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 108,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 10, 14),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Text(
                      'Tasbeeh',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isAdmin)
                    IconButton(
                      tooltip: 'Add Dua to Carousel',
                      onPressed: _openAddDuaDialog,
                      icon: const Icon(Icons.add_circle_outline_rounded,
                          color: Colors.white),
                    ),
                  IconButton(
                    tooltip: _soundEnabled ? 'Mute Click' : 'Enable Click',
                    onPressed: () {
                      setState(() => _soundEnabled = !_soundEnabled);
                      _savePrefs();
                    },
                    icon: Icon(
                      _soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Reset Counter',
                    onPressed: _resetCurrent,
                    icon:
                        const Icon(Icons.refresh_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(height: 12),
                      // Side-peeking horizontal swipeable Dua carousel matching video animation
                      SizedBox(
                        height: 184,
                  child: duasAsync.when(
                    data: (duas) {
                      final items = duas.isEmpty
                          ? const [
                              TasbihDua(
                                duaId: 'fallback_1',
                                arabicText: 'سُبْحَانَ اللَّهِ',
                                transliteration: 'Subḥān Allāh',
                                meaning: 'Glory be to Allah',
                                referenceCode: 'Tasbih',
                              ),
                            ]
                          : duas;
                      return PageView.builder(
                        controller: _duaPageCtrl,
                        itemCount: items.length,
                        onPageChanged: (_) => setState(() => _count = 0),
                        itemBuilder: (_, idx) {
                          final d = items[idx];
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.softMintTint,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.primarySage
                                      .withValues(alpha: 0.35),
                                  width: 1.3,
                                ),
                              ),
                              child: Stack(
                                children: [
                                  Center(
                                    child: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            d.arabicText,
                                            textAlign: TextAlign.center,
                                            textDirection: TextDirection.rtl,
                                            style: const TextStyle(
                                              fontSize: 23,
                                              height: 1.45,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          if (d.transliteration.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              d.transliteration,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primarySage,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Text(
                                            d.meaning,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          if (d.referenceCode.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              d.referenceCode,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.secondaryJade,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (isAdmin && d.duaId != 'fallback_1')
                                    Positioned(
                                      top: -8,
                                      right: -8,
                                      child: IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                          color: AppColors.unlistedRed,
                                        ),
                                        onPressed: () async {
                                          await ref
                                              .read(repositoryProvider)
                                              .deleteTasbihDua(d.duaId);
                                          ref.invalidate(tasbihDuasProvider);
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '$_count',
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primarySage,
                                  ),
                                ),
                                TextSpan(
                                  text: ' / $_target',
                                  style: const TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            'Total: $_lifetimeTotal',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      IconButton.filledTonal(
                        tooltip: 'Edit Target Count',
                        onPressed: _editTargetDialog,
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Animated Curved Bead String matching the user's video
                SizedBox(
                  height: 124,
                  width: double.infinity,
                  child: GestureDetector(
                    onTap: _increment,
                    onHorizontalDragEnd: (_) => _increment(),
                    child: AnimatedBuilder(
                      animation: _beadAnimCtrl,
                      builder: (_, __) => CustomPaint(
                        painter: _SlidingBeadCordPainter(
                          slideT: Curves.easeOutCubic.transform(
                            _beadAnimCtrl.value,
                          ),
                          count: _count,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _increment,
                  onHorizontalDragEnd: (_) => _increment(),
                  onVerticalDragEnd: (_) => _increment(),
                  child: Column(
                    children: [
                      Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.softMintTint,
                          border: Border.all(
                            color: AppColors.primarySage.withValues(alpha: 0.35),
                            width: 1.8,
                          ),
                        ),
                        child: const Icon(
                          Icons.fingerprint_rounded,
                          size: 60,
                          color: AppColors.primarySage,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Swipe',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlidingBeadCordPainter extends CustomPainter {
  final double slideT;
  final int count;

  const _SlidingBeadCordPainter({required this.slideT, required this.count});

  Offset _pointOnArc(Size size, double t) {
    final p0 = Offset(-16, size.height * 0.94);
    final p1 = Offset(size.width * 0.50, -size.height * 0.16);
    final p2 = Offset(size.width + 16, size.height * 0.94);
    final inv = 1.0 - t;
    return Offset(
      inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx,
      inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy,
    );
  }

  void _drawWoodenBead(Canvas canvas, Offset center, double radius) {
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.35, -0.35),
        radius: 0.9,
        colors: [
          Color(0xFFD67843),
          Color(0xFF9E4419),
          Color(0xFF5C2208),
        ],
      ).createShader(rect);
    canvas.drawCircle(
      center + const Offset(0, 3),
      radius * 0.96,
      Paint()..color = Colors.black.withValues(alpha: 0.16),
    );
    canvas.drawCircle(center, radius, paint);
    canvas.drawCircle(
      center + Offset(-radius * 0.30, -radius * 0.30),
      radius * 0.22,
      Paint()..color = Colors.white.withValues(alpha: 0.30),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cordPaint = Paint()
      ..color = const Color(0xFF8C4C27)
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..moveTo(-16, size.height * 0.94)
      ..quadraticBezierTo(
        size.width * 0.50,
        -size.height * 0.16,
        size.width + 16,
        size.height * 0.94,
      );
    canvas.drawPath(path, cordPaint);

    // Left resting beads (perspective smaller toward left edge)
    const leftPositions = [0.06, 0.13, 0.21, 0.31];
    for (var i = 0; i < leftPositions.length; i++) {
      final pos = _pointOnArc(size, leftPositions[i]);
      final r = 13.0 + i * 3.5;
      _drawWoodenBead(canvas, pos, r);
    }

    // Center active bead sliding smoothly across gap (0.68 -> 0.42)
    final activeT = count == 0 ? 0.68 : (0.68 - slideT * 0.26);
    _drawWoodenBead(canvas, _pointOnArc(size, activeT), 24.0);

    // Right resting beads
    const rightPositions = [0.76, 0.85, 0.93];
    for (var i = 0; i < rightPositions.length; i++) {
      final pos = _pointOnArc(size, rightPositions[i]);
      final r = 21.0 - i * 3.2;
      _drawWoodenBead(canvas, pos, r);
    }
  }

  @override
  bool shouldRepaint(covariant _SlidingBeadCordPainter old) =>
      old.slideT != slideT || old.count != count;
}
