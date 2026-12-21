import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';

class QiblaScreen extends ConsumerStatefulWidget {
  const QiblaScreen({super.key});

  @override
  ConsumerState<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends ConsumerState<QiblaScreen> {
  StreamSubscription<CompassEvent>? _compassSub;
  double _deviceHeadingDeg = 0;
  bool _hasSensor = false;
  bool _locating = false;

  static const double _kaabaLat = 21.422487;
  static const double _kaabaLng = 39.826206;

  @override
  void initState() {
    super.initState();
    _initCompass();
  }

  void _initCompass() {
    try {
      _compassSub = FlutterCompass.events?.listen((event) {
        final heading = event.heading;
        if (heading != null && mounted) {
          setState(() {
            _hasSensor = true;
            _deviceHeadingDeg = (heading + 360) % 360;
          });
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    super.dispose();
  }

  double _calculateQiblaBearing(double lat, double lng) {
    final phi1 = lat * math.pi / 180.0;
    final phi2 = _kaabaLat * math.pi / 180.0;
    final dLambda = (_kaabaLng - lng) * math.pi / 180.0;

    final y = math.sin(dLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    final bearing = math.atan2(y, x) * 180.0 / math.pi;
    return (bearing + 360.0) % 360.0;
  }

  String _cardinalDirection(double deg) {
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    return dirs[((deg + 22.5) ~/ 45) % 8];
  }

  Future<void> _refreshGps() async {
    setState(() => _locating = true);
    final ok =
        await ref.read(appSessionProvider.notifier).requestDeviceLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Using your selected city coordinates. Allow GPS for exact position.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final qiblaBearing =
        _calculateQiblaBearing(session.latitude, session.longitude);
    final relativeAngleRad =
        (qiblaBearing - _deviceHeadingDeg) * math.pi / 180.0;
    final compassRotationRad = -_deviceHeadingDeg * math.pi / 180.0;
    final diff = ((qiblaBearing - _deviceHeadingDeg + 540) % 360) - 180;
    final isAligned = _hasSensor && diff.abs() <= 5;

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
                      'Qibla Direction',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh GPS',
                    onPressed: _locating ? null : _refreshGps,
                    icon: _locating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded,
                            color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                child: Column(
                  children: [
                    Text(
                      session.cityName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primarySage,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: 274,
                      height: 274,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedRotation(
                            turns: compassRotationRad / (2 * math.pi),
                            duration: const Duration(milliseconds: 140),
                            child: Container(
                              width: 260,
                              height: 260,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.surface,
                                border: Border.all(
                                  color: isAligned
                                      ? AppColors.verifiedGreen
                                      : AppColors.primarySage
                                          .withValues(alpha: 0.35),
                                  width: isAligned ? 4 : 3,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primarySage
                                        .withValues(alpha: 0.12),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  const Align(
                                    alignment: Alignment.topCenter,
                                    child: Padding(
                                      padding: EdgeInsets.only(top: 12),
                                      child: Text(
                                        'N',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 18,
                                          color: AppColors.primaryDeep,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: EdgeInsets.only(bottom: 12),
                                      child: Text(
                                        'S',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Align(
                                    alignment: Alignment.centerRight,
                                    child: Padding(
                                      padding: EdgeInsets.only(right: 14),
                                      child: Text(
                                        'E',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Padding(
                                      padding: EdgeInsets.only(left: 14),
                                      child: Text(
                                        'W',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: Container(
                                      width: 196,
                                      height: 196,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isAligned
                                            ? AppColors.verifiedBg
                                            : AppColors.softMintTint,
                                        border: Border.all(
                                          color: AppColors.softBorder,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          AnimatedRotation(
                            turns: relativeAngleRad / (2 * math.pi),
                            duration: const Duration(milliseconds: 140),
                            child: SizedBox(
                              width: 214,
                              height: 214,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Align(
                                    alignment: Alignment.topCenter,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1E2421),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFFD9AF4D),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.mosque_rounded,
                                        size: 18,
                                        color: Color(0xFFD9AF4D),
                                      ),
                                    ),
                                  ),
                                  CustomPaint(
                                    size: const Size(24, 130),
                                    painter: _NeedlePainter(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: 14,
                            height: 14,
                            decoration: const BoxDecoration(
                              color: AppColors.surface,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: isAligned
                            ? AppColors.verifiedBg
                            : AppColors.softContainer,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isAligned
                              ? AppColors.verifiedGreen
                              : AppColors.softBorder,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E2421),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.explore_rounded,
                              color: Color(0xFFD9AF4D),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${qiblaBearing.round()}° ${_cardinalDirection(qiblaBearing)}',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                isAligned
                                    ? 'Facing Kaaba (Aligned)'
                                    : 'Towards Kaaba (Makkah)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isAligned
                                      ? AppColors.verifiedGreen
                                      : AppColors.primaryDeep,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _hasSensor
                          ? 'Hold device flat and rotate to align Kaaba icon • Heading: ${_deviceHeadingDeg.round()}°'
                          : 'Compass sensor unavailable on this device — Qibla bearing is ${qiblaBearing.round()}° ${_cardinalDirection(qiblaBearing)} from true North.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final northPaint = Paint()..color = AppColors.primarySage;
    final southPaint =
        Paint()..color = AppColors.secondaryJade.withValues(alpha: 0.45);

    final top = Path()
      ..moveTo(cx, 12)
      ..lineTo(cx + 10, cy)
      ..lineTo(cx - 10, cy)
      ..close();
    canvas.drawPath(top, northPaint);

    final bottom = Path()
      ..moveTo(cx, size.height - 12)
      ..lineTo(cx + 10, cy)
      ..lineTo(cx - 10, cy)
      ..close();
    canvas.drawPath(bottom, southPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
