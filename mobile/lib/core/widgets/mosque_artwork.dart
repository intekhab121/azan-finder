import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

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

/// Deep jewel emerald header with glowing golden mosque skyline & crescent moon
/// inspired by the vibrant Ilmora UI theme.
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
            Color(0xFF062C1E),
            Color(0xFF0D4A33),
            Color(0xFF166847),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF062C1E).withValues(alpha: 0.22),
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
