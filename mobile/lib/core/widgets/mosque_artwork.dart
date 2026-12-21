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
          colors: [Color(0xFFD6EDE0), Color(0xFFEAF5EE), Color(0xFFF3F8F5)],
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

/// Deep emerald header with mosque dome silhouette used across the 3-tab
/// Azan Finder UI (Home, Explore, Tools, Community, Profile).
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
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0A5C3B),
            Color(0xFF0F6B47),
            Color(0xFF1E8359),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _SkylineSilhouettePainter(
                alpha: 0.14,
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
    final paint = Paint()
      ..color = (isDarkBg ? Colors.white : const Color(0xFF1A7B55))
          .withValues(alpha: alpha)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(size.width * 0.72, size.height * 0.24),
      13,
      paint,
    );
    final cut = Paint()
      ..color = isDarkBg ? const Color(0xFF14724C) : const Color(0xFFDCEEE4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.72 + 5, size.height * 0.24 - 3),
      11,
      cut,
    );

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
        baseY - 70,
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
