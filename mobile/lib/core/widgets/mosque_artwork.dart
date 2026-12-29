import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/time_utils.dart';

/// Soft sage Islamic mosque skyline backdrop matching the uploaded UI mockups.
class MosqueSkylineHeader extends StatelessWidget {
  final Widget child;
  final double height;

  const MosqueSkylineHeader({
    super.key,
    required this.child,
    this.height = 190,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: height),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFE4E6D9), Color(0xFFEFECE1), Color(0xFFF3F0E6)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _SkylineSilhouettePainter(alpha: 0.09)),
          ),
          SafeArea(bottom: false, child: child),
        ],
      ),
    );
  }
}

/// Royal Andalusian Jewel Header with geometric arabesque corner lattice,
/// scalloped emerald arch, animated glowing stained-glass windows, and curved
/// champagne-gold bottom transition.
class AndalusianArchHeader extends StatefulWidget {
  final Widget child;
  final double minHeight;

  const AndalusianArchHeader({
    super.key,
    required this.child,
    this.minHeight = 250,
  });

  @override
  State<AndalusianArchHeader> createState() => _AndalusianArchHeaderState();
}

class _AndalusianArchHeaderState extends State<AndalusianArchHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowCtrl;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: widget.minHeight),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _glowCtrl,
              builder: (_, __) => CustomPaint(
                painter: _AndalusianArchPainter(
                  glowProgress: Curves.easeInOut.transform(_glowCtrl.value),
                ),
              ),
            ),
          ),
          SafeArea(bottom: false, child: widget.child),
        ],
      ),
    );
  }
}

class _AndalusianArchPainter extends CustomPainter {
  final double glowProgress;
  const _AndalusianArchPainter({required this.glowProgress});

  @override
  void paint(Canvas canvas, Size size) {
    final curveDepth = 26.0;
    final bottomArch = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - curveDepth)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + curveDepth * 0.85,
        0,
        size.height - curveDepth,
      )
      ..close();

    // Rich deep Andalusian forest emerald background
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF042117),
          Color(0xFF083927),
          Color(0xFF0D4E35),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(bottomArch, bgPaint);

    // Clip decorative lattice & glowing arched windows inside the curved header
    canvas.save();
    canvas.clipPath(bottomArch);

    // Subtle geometric lattice grid in upper corners
    final latticePaint = Paint()
      ..color = const Color(0xFFE5BA66).withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    const step = 22.0;
    for (double x = -size.height * 0.5; x < size.width + size.height; x += step) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + 120, 120),
        latticePaint,
      );
      canvas.drawLine(
        Offset(x + 120, 0),
        Offset(x, 120),
        latticePaint,
      );
    }

    // Center Andalusian scalloped arch framing the glowing windows above the greeting text
    final cx = size.width * 0.5;
    const archTop = 10.0;
    final archGlowAlpha = 0.24 + glowProgress * 0.16;

    // Soft radial backlight behind the three windows
    final radialGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFF6D585).withValues(alpha: archGlowAlpha),
          const Color(0xFF083927).withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(cx, archTop + 44), radius: 92),
      );
    canvas.drawCircle(Offset(cx, archTop + 44), 92, radialGlow);

    // Outer scalloped Moorish arch silhouette
    final outerArch = Path()
      ..moveTo(0, 102)
      ..quadraticBezierTo(size.width * 0.12, 30, cx - 86, 30)
      ..quadraticBezierTo(cx, archTop - 6, cx + 86, 30)
      ..quadraticBezierTo(size.width * 0.88, 30, size.width, 102);
    canvas.drawPath(
      outerArch,
      Paint()
        ..color = const Color(0xFFDDAE52).withValues(alpha: 0.58)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Draw 3 glowing arched stained-glass windows positioned cleanly above Assalamu Alaikum
    _drawStainedWindow(
      canvas,
      Offset(cx, archTop + 34),
      38,
      46,
      glowProgress,
      isCenter: true,
    );
    _drawStainedWindow(
      canvas,
      Offset(cx - 66, archTop + 40),
      22,
      30,
      glowProgress,
    );
    _drawStainedWindow(
      canvas,
      Offset(cx + 66, archTop + 40),
      22,
      30,
      glowProgress,
    );

    canvas.restore();

    // Champagne gold rim line tracing bottom arch edge
    final rimPath = Path()
      ..moveTo(0, size.height - curveDepth)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + curveDepth * 0.85,
        size.width,
        size.height - curveDepth,
      );
    canvas.drawPath(
      rimPath,
      Paint()
        ..color = const Color(0xFFE3B761).withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  void _drawStainedWindow(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    double glow, {
    bool isCenter = false,
  }) {
    final left = center.dx - w / 2;
    final right = center.dx + w / 2;
    final top = center.dy - h / 2;
    final bottom = center.dy + h / 2;

    final archPath = Path()
      ..moveTo(left, bottom)
      ..lineTo(left, top + w * 0.48)
      ..quadraticBezierTo(left, top + w * 0.22, center.dx, top)
      ..quadraticBezierTo(right, top + w * 0.22, right, top + w * 0.48)
      ..lineTo(right, bottom)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Color.lerp(
            const Color(0xFFF6D98B),
            const Color(0xFFFFEBB3),
            glow,
          )!,
          const Color(0xFFC98F35).withValues(alpha: isCenter ? 0.58 : 0.48),
          const Color(0xFF0A432D).withValues(alpha: 0.08),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(left, top, w, h));
    canvas.drawPath(archPath, fillPaint);

    // Subtle geometric cross mullions inside each stained window
    final framePaint = Paint()
      ..color = const Color(0xFFE6BE6A).withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawPath(archPath, framePaint);

    canvas.save();
    canvas.clipPath(archPath);
    final lattice = Paint()
      ..color = const Color(0xFF8C5B19).withValues(alpha: 0.28)
      ..strokeWidth = 0.8;
    for (double y = top; y < bottom; y += 9) {
      canvas.drawLine(Offset(left, y), Offset(right, y + 12), lattice);
      canvas.drawLine(Offset(right, y), Offset(left, y + 12), lattice);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AndalusianArchPainter oldDelegate) =>
      oldDelegate.glowProgress != glowProgress;
}

/// Curved 5-Prayer Horizon Arc Clock matching the user's selected Desert/Olive
/// horizon arc design wrapped inside the Royal Emerald Jewel palette.
class PrayerHorizonClockCard extends StatefulWidget {
  final PrayerTimings timings;
  final NextPrayerInfo nextPrayer;
  final bool use24Hour;
  final String? masjidName;
  final PrayerAlertSoundMode soundMode;
  final VoidCallback onCycleSoundMode;
  final VoidCallback onTapCard;

  const PrayerHorizonClockCard({
    super.key,
    required this.timings,
    required this.nextPrayer,
    required this.use24Hour,
    this.masjidName,
    required this.soundMode,
    required this.onCycleSoundMode,
    required this.onTapCard,
  });

  @override
  State<PrayerHorizonClockCard> createState() => _PrayerHorizonClockCardState();
}

class _PrayerHorizonClockCardState extends State<PrayerHorizonClockCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  double _computeHorizonProgress() {
    final now = DateTime.now();
    final nowMins = now.hour * 60 + now.minute;
    int toMins(String hhmm) {
      final p = TimeUtils.parseHHmm(hhmm);
      return p.hour * 60 + p.minute;
    }

    final fajr = toMins(widget.timings.fajrJamaat);
    final dhuhr = toMins(widget.timings.dhuhrJamaat);
    final asr = toMins(widget.timings.asrJamaat);
    final maghrib = toMins(widget.timings.maghribJamaat);
    final isha = toMins(widget.timings.ishaJamaat);
    final prayerStops = [fajr, dhuhr, asr, maghrib, isha];
    const stopPositions = [0.12, 0.31, 0.50, 0.69, 0.88];

    // 5-prayer arc (Fajr -> Dhuhr -> Asr -> Maghrib -> Isha) with sun at 0.0 and moon at 1.0:
    // - After Isha until 11:59 PM: dot rests near Moon (0.88 -> 0.98)
    // - After 12:00 AM midnight until Fajr: dot resets to Sun side (0.02 -> 0.12) moving toward Fajr!
    if (nowMins < fajr) {
      final dawnSpan = math.max(1, fajr);
      final frac = (nowMins / dawnSpan).clamp(0.0, 1.0);
      return (0.02 + frac * (stopPositions.first - 0.02)).clamp(0.02, 0.12);
    }
    if (nowMins >= isha) {
      final nightBeforeMidnight = math.max(1, 1440 - isha);
      final frac = ((nowMins - isha) / nightBeforeMidnight).clamp(0.0, 1.0);
      return (stopPositions.last + frac * (0.98 - stopPositions.last))
          .clamp(0.88, 0.98);
    }
    for (var i = 0; i < prayerStops.length - 1; i++) {
      if (nowMins >= prayerStops[i] && nowMins <= prayerStops[i + 1]) {
        final span = math.max(1, prayerStops[i + 1] - prayerStops[i]);
        final frac = (nowMins - prayerStops[i]) / span;
        return stopPositions[i] +
            frac * (stopPositions[i + 1] - stopPositions[i]);
      }
    }
    return 0.5;
  }

  @override
  Widget build(BuildContext context) {
    final progress = _computeHorizonProgress();
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: widget.onTapCard,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0A3E2B), Color(0xFF05271A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFE2B55A).withValues(alpha: 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF041D13).withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            SizedBox(
              height: 142,
              width: double.infinity,
              child: AnimatedBuilder(
                animation: _pulseCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _HorizonArcClockPainter(
                    progress: progress,
                    pulse: _pulseCtrl.value,
                    activePrayerKey: widget.nextPrayer.prayerKey,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFFE8B454).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${widget.nextPrayer.prayerName} in ${TimeUtils.formatCountdown(widget.nextPrayer.timeRemaining)}',
                          style: const TextStyle(
                            color: Color(0xFFF3C86A),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        TimeUtils.formatTime(
                          widget.nextPrayer.jamaat24h,
                          use24Hour: widget.use24Hour,
                        ),
                        style: const TextStyle(
                          color: Color(0xFFFCF9F0),
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.mosque_rounded,
                    size: 14,
                    color: Color(0xFFE8B454),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.masjidName ?? 'Local Reference Schedule',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFDCEADF),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: widget.onCycleSoundMode,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8B454).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              const Color(0xFFE8B454).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            switch (widget.soundMode) {
                              PrayerAlertSoundMode.sound =>
                                Icons.volume_up_rounded,
                              PrayerAlertSoundMode.vibrate =>
                                Icons.vibration_rounded,
                              PrayerAlertSoundMode.silent =>
                                Icons.volume_off_rounded,
                            },
                            size: 13,
                            color: const Color(0xFFF6DF9E),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            switch (widget.soundMode) {
                              PrayerAlertSoundMode.sound => 'Sound',
                              PrayerAlertSoundMode.vibrate => 'Vibrate',
                              PrayerAlertSoundMode.silent => 'Muted',
                            },
                            style: const TextStyle(
                              color: Color(0xFFF6DF9E),
                              fontSize: 11,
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
          ],
        ),
      ),
    );
  }
}

class _HorizonArcClockPainter extends CustomPainter {
  final double progress;
  final double pulse;
  final String activePrayerKey;

  const _HorizonArcClockPainter({
    required this.progress,
    required this.pulse,
    required this.activePrayerKey,
  });

  Offset _pointOnQuad(Offset p0, Offset p1, Offset p2, double t) {
    final u = 1 - t;
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p0 = Offset(24, size.height - 20);
    final p1 = Offset(size.width * 0.5, -18);
    final p2 = Offset(size.width - 24, size.height - 20);

    // Full muted horizon path
    final trackPath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);
    canvas.drawPath(
      trackPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Lit golden segment up to `progress`
    final litPath = Path()..moveTo(p0.dx, p0.dy);
    const steps = 36;
    final maxStep = (steps * progress).clamp(1, steps).round();
    for (var i = 1; i <= maxStep; i++) {
      final t = (i / steps).clamp(0.0, progress);
      final pt = _pointOnQuad(p0, p1, p2, t);
      litPath.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(
      litPath,
      Paint()
        ..color = const Color(0xFFE8A83E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Left sunrise sun icon (t = 0.0)
    final sunIconPos = Offset(p0.dx - 11, p0.dy + 4);
    final sunIconPaint = Paint()
      ..color = const Color(0xFFF3C86A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(sunIconPos, 4.0, sunIconPaint);
    for (var a = 0; a < 8; a++) {
      final rad = (a * math.pi) / 4;
      canvas.drawLine(
        Offset(
          sunIconPos.dx + math.cos(rad) * 5.6,
          sunIconPos.dy + math.sin(rad) * 5.6,
        ),
        Offset(
          sunIconPos.dx + math.cos(rad) * 7.6,
          sunIconPos.dy + math.sin(rad) * 7.6,
        ),
        sunIconPaint,
      );
    }

    // Right crescent moon icon (t = 1.0)
    final moonPos = Offset(p2.dx + 11, p2.dy + 4);
    canvas.saveLayer(
      Rect.fromCircle(center: moonPos, radius: 9),
      Paint(),
    );
    canvas.drawCircle(
      moonPos,
      5.8,
      Paint()..color = const Color(0xFFF3C86A),
    );
    canvas.drawCircle(
      Offset(moonPos.dx - 2.6, moonPos.dy - 1.8),
      4.8,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();

    // 5 prayer stops matching user's horizon arc sketch (Fajr, Dhuhr, Asr at top peak, Maghrib, Isha)
    const stops = [
      (t: 0.12, key: 'fajr', label: 'Fajr', dxShift: -12.0, dyOffset: 10.0),
      (t: 0.31, key: 'dhuhr', label: 'Dhuhr', dxShift: -6.0, dyOffset: -15.0),
      (t: 0.50, key: 'asr', label: 'Asr', dxShift: 0.0, dyOffset: -16.0),
      (t: 0.69, key: 'maghrib', label: 'Maghrib', dxShift: 6.0, dyOffset: -15.0),
      (t: 0.88, key: 'isha', label: 'Isha', dxShift: 12.0, dyOffset: 10.0),
    ];

    for (final s in stops) {
      final pt = _pointOnQuad(p0, p1, p2, s.t);
      final reached = progress >= s.t;
      final isUpcoming = s.key == activePrayerKey ||
          (s.key == 'dhuhr' && activePrayerKey == 'jumuah');
      canvas.drawCircle(
        pt,
        isUpcoming ? 4.4 : 3.4,
        Paint()
          ..color = isUpcoming
              ? const Color(0xFFF7D47A)
              : reached
                  ? const Color(0xFFE8A83E)
                  : Colors.white.withValues(alpha: 0.3),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: s.label,
          style: TextStyle(
            color: isUpcoming
                ? const Color(0xFFF7DF97)
                : reached
                    ? const Color(0xFFE7EFEA)
                    : Colors.white.withValues(alpha: 0.48),
            fontSize: isUpcoming ? 11 : 10,
            fontWeight: isUpcoming ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(pt.dx - tp.width / 2 + s.dxShift, pt.dy + s.dyOffset - 5),
      );
    }

    // Glowing live solar dot along the horizon arc
    final sunPt = _pointOnQuad(p0, p1, p2, progress.clamp(0.02, 0.98));
    canvas.drawCircle(
      sunPt,
      11 + pulse * 3.5,
      Paint()
        ..color = const Color(0xFFEFA93A).withValues(alpha: 0.28 + pulse * 0.14),
    );
    canvas.drawCircle(
      sunPt,
      6.2,
      Paint()..color = const Color(0xFFF5C15C),
    );
  }

  @override
  bool shouldRepaint(covariant _HorizonArcClockPainter old) =>
      old.progress != progress ||
      old.pulse != pulse ||
      old.activePrayerKey != activePrayerKey;
}

enum TileFinish3D { emerald, gold, ivory }

/// Tactile glossy 3D rounded-square button matching the Royal Andalusian UI tiles.
class GlossyTile3D extends StatefulWidget {
  final TileFinish3D finish;
  final IconData? icon;
  final Widget? customIcon;
  final String label;
  final VoidCallback onTap;
  final double size;

  const GlossyTile3D({
    super.key,
    required this.finish,
    this.icon,
    this.customIcon,
    required this.label,
    required this.onTap,
    this.size = 62,
  });

  @override
  State<GlossyTile3D> createState() => _GlossyTile3DState();
}

class _GlossyTile3DState extends State<GlossyTile3D> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final (gradColors, iconColor, shadowColor, borderColor) =
        switch (widget.finish) {
      TileFinish3D.emerald => (
          const [Color(0xFF145E41), Color(0xFF062C1E)],
          const Color(0xFFF2C86D),
          const Color(0xFF062C1E).withValues(alpha: 0.28),
          const Color(0xFF287D59).withValues(alpha: 0.55),
        ),
      TileFinish3D.gold => (
          const [Color(0xFFF0D48C), Color(0xFFCB963D)],
          const Color(0xFF062C1E),
          const Color(0xFF9F7222).withValues(alpha: 0.26),
          const Color(0xFFFFE7A8).withValues(alpha: 0.8),
        ),
      TileFinish3D.ivory => (
          const [Color(0xFFFFFFFF), Color(0xFFEDE6D4)],
          AppColors.primarySage,
          const Color(0xFF6B624B).withValues(alpha: 0.16),
          const Color(0xFFFFFFFF),
        ),
    };

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.93 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: gradColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: shadowColor,
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 2,
                    left: 6,
                    right: 6,
                    child: Container(
                      height: 12,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.26),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: widget.customIcon ??
                        Icon(widget.icon, color: iconColor, size: 28),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              widget.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Deep jewel emerald header with glowing golden mosque skyline & crescent moon.
class EmeraldMosqueHeader extends StatelessWidget {
  final Widget child;
  final double minHeight;

  const EmeraldMosqueHeader({
    super.key,
    required this.child,
    this.minHeight = 112,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF042217),
            Color(0xFF0A3E2A),
            Color(0xFF135B3E),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFE3B761).withValues(alpha: 0.55),
            width: 1.5,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF05271B).withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _SkylineSilhouettePainter(
                alpha: 0.22,
                isDarkBg: true,
              ),
            ),
          ),
          SafeArea(bottom: false, child: child),
        ],
      ),
    );
  }
}

class _SkylineSilhouettePainter extends CustomPainter {
  final double alpha;
  final bool isDarkBg;

  const _SkylineSilhouettePainter({
    this.alpha = 0.09,
    this.isDarkBg = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final silhouetteColor =
        isDarkBg ? const Color(0xFF041D14) : const Color(0xFF145C40);
    final paint = Paint()
      ..color = silhouetteColor.withValues(alpha: isDarkBg ? 0.55 : alpha)
      ..style = PaintingStyle.fill;

    // Luminous golden crescent moon & tiny twilight stars in sky
    final moonPaint = Paint()
      ..color = (isDarkBg ? const Color(0xFFF7DF97) : const Color(0xFF145C40))
          .withValues(alpha: isDarkBg ? 0.85 : 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.23),
      13,
      moonPaint,
    );
    final cut = Paint()
      ..color = isDarkBg ? const Color(0xFF11583C) : const Color(0xFFECE9DD)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.72 + 5, size.height * 0.23 - 3),
      11,
      cut,
    );

    if (isDarkBg) {
      final starPaint = Paint()
        ..color = const Color(0xFFF9E6A7).withValues(alpha: 0.65);
      canvas.drawCircle(
        Offset(size.width * 0.62, size.height * 0.19),
        1.6,
        starPaint,
      );
      canvas.drawCircle(
        Offset(size.width * 0.83, size.height * 0.16),
        1.8,
        starPaint,
      );
      canvas.drawCircle(
        Offset(size.width * 0.55, size.height * 0.28),
        1.3,
        starPaint,
      );
    }

    final baseY = size.height;
    final path = Path()
      ..moveTo(0, baseY)
      ..lineTo(0, baseY - 22)
      ..lineTo(size.width * 0.10, baseY - 22)
      ..lineTo(size.width * 0.12, baseY - 58)
      ..lineTo(size.width * 0.15, baseY - 58)
      ..lineTo(size.width * 0.17, baseY - 22)
      ..lineTo(size.width * 0.34, baseY - 22)
      ..quadraticBezierTo(
        size.width * 0.50,
        baseY - 72,
        size.width * 0.66,
        baseY - 22,
      )
      ..lineTo(size.width * 0.82, baseY - 22)
      ..lineTo(size.width * 0.84, baseY - 64)
      ..lineTo(size.width * 0.87, baseY - 64)
      ..lineTo(size.width * 0.89, baseY - 22)
      ..lineTo(size.width, baseY - 22)
      ..lineTo(size.width, baseY)
      ..close();
    canvas.drawPath(path, paint);

    // Warm glowing arched mosque windows like the Ilmora night banner
    if (isDarkBg) {
      final glowPaint = Paint()
        ..color = const Color(0xFFF5C76B).withValues(alpha: 0.72)
        ..style = PaintingStyle.fill;
      for (final xFrac in [0.43, 0.50, 0.57, 0.75, 0.855, 0.135]) {
        final cx = size.width * xFrac;
        final isCenter = xFrac == 0.50;
        final w = isCenter ? 10.0 : 5.5;
        final h = isCenter ? 15.0 : 9.0;
        final rect = RRect.fromRectAndCorners(
          Rect.fromCenter(
            center: Offset(cx, baseY - h * 0.65),
            width: w,
            height: h,
          ),
          topLeft: Radius.circular(w / 2),
          topRight: Radius.circular(w / 2),
        );
        canvas.drawRRect(rect, glowPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkylineSilhouettePainter oldDelegate) =>
      oldDelegate.alpha != alpha || oldDelegate.isDarkBg != isDarkBg;
}

/// Crisp mosque thumbnail tile (shows uploaded photoUrl if available, or clean Islamic dome card).
class MosqueThumbnail extends StatelessWidget {
  final String? photoUrl;
  final double size;
  final bool isVerified;

  const MosqueThumbnail({
    super.key,
    this.photoUrl,
    this.size = 64,
    this.isVerified = true,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isVerified
                ? const [Color(0xFFD5ECE0), Color(0xFFBCE0CD)]
                : const [Color(0xFFF6E3E3), Color(0xFFEDD0D0)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: photoUrl != null && photoUrl!.isNotEmpty
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallbackIcon(),
              )
            : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() => Center(
        child: Icon(
          Icons.mosque_rounded,
          size: size * 0.48,
          color: isVerified ? AppColors.primarySage : AppColors.unlistedRed,
        ),
      );
}

/// Emerald Tasbih bead-loop + pendant icon matching the uploaded Tasbih icon.
class TasbihBeadLoopIcon extends StatelessWidget {
  final double size;
  final Color color;

  const TasbihBeadLoopIcon({
    super.key,
    this.size = 26,
    this.color = AppColors.primarySage,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _TasbihLoopPainter(color),
    );
  }
}

class _TasbihLoopPainter extends CustomPainter {
  final Color color;
  const _TasbihLoopPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.06;

    final cx = size.width * 0.54;
    final cy = size.height * 0.43;
    final r = size.width * 0.31;
    canvas.drawCircle(Offset(cx, cy), r, stroke);

    // 10 beads around the loop
    const beads = 10;
    for (var i = 0; i < beads; i++) {
      final angle = (i / beads) * 6.283185;
      final bx = cx + r * 0.98 * _cos(angle);
      final by = cy + r * 0.98 * _sin(angle);
      canvas.drawCircle(Offset(bx, by), size.width * 0.088, fill);
    }

    // Elongated teardrop tassel on bottom-left
    final tassel = Path()
      ..moveTo(cx - r * 0.65, cy + r * 0.65)
      ..quadraticBezierTo(
        size.width * 0.10,
        size.height * 0.78,
        size.width * 0.14,
        size.height * 0.90,
      )
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.95,
        cx - r * 0.45,
        cy + r * 0.72,
      )
      ..close();
    canvas.drawPath(tassel, stroke);
  }

  double _cos(double a) {
    // Taylor-free exact lookup via dart:math not needed if kept tiny, wait use dart:math style
    var x = a % 6.283185307;
    if (x > 3.14159265) x -= 6.283185307;
    final x2 = x * x;
    return 1 - x2 / 2 + x2 * x2 / 24 - x2 * x2 * x2 / 720;
  }

  double _sin(double a) => _cos(a - 1.570796326);

  @override
  bool shouldRepaint(covariant _TasbihLoopPainter old) => old.color != color;
}
