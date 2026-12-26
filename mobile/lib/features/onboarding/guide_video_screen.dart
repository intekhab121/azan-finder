import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/widgets/mosque_artwork.dart';

class GuideVideoScreen extends ConsumerStatefulWidget {
  final bool isReplay;

  const GuideVideoScreen({super.key, this.isReplay = false});

  @override
  ConsumerState<GuideVideoScreen> createState() => _GuideVideoScreenState();
}

class _GuideVideoScreenState extends ConsumerState<GuideVideoScreen> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _muted = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    if (mounted) {
      setState(() {
        _failed = false;
        _initialized = false;
      });
    }
    try {
      await _controller?.dispose();
      _controller = null;
    } catch (_) {}

    VideoPlayerController? ctrl;
    // Try direct uncompressed APK asset playback first (streams directly with 0 RAM spike
    // now that build.gradle noCompress + proguard media3 keep rules are configured).
    try {
      ctrl = VideoPlayerController.asset('assets/videos/azan_finder_guide.mp4');
      await ctrl.initialize().timeout(const Duration(seconds: 6));
    } catch (_) {
      try {
        await ctrl?.dispose();
      } catch (_) {}
      ctrl = null;
    }

    // Fallback to temp-file FileDataSource if direct AssetDataSource is blocked by OEM ROM
    if (ctrl == null) {
      try {
        final data = await rootBundle
            .load('assets/videos/azan_finder_guide.mp4')
            .timeout(const Duration(seconds: 8));
        final tmpDir = await getTemporaryDirectory();
        final outFile = File('${tmpDir.path}/azan_finder_guide_v3.mp4');
        if (!await outFile.exists() ||
            await outFile.length() != data.lengthInBytes) {
          await outFile.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            flush: true,
          );
        }
        ctrl = VideoPlayerController.file(outFile);
        await ctrl.initialize().timeout(const Duration(seconds: 6));
      } catch (_) {
        try {
          await ctrl?.dispose();
        } catch (_) {}
        ctrl = null;
      }
    }

    if (ctrl == null) {
      if (mounted) setState(() => _failed = true);
      return;
    }

    try {
      await ctrl.setLooping(false);
      await ctrl.play();
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) {
        setState(() {
          _controller = ctrl;
          _initialized = true;
          _failed = false;
        });
      } else {
        await ctrl.dispose();
      }
    } catch (_) {
      await ctrl.dispose();
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await _controller?.pause();
    if (widget.isReplay) {
      if (mounted) Navigator.pop(context);
      return;
    }
    await ref.read(appSessionProvider.notifier).completeGuideVideo();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final isPlaying = ctrl?.value.isPlaying ?? false;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 118,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.ondemand_video_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Welcome to Azan Finder',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Quick guide to find masjids, timings & alerts',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      widget.isReplay ? 'Close' : 'Skip',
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E291D),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.softBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _failed
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.mosque_rounded,
                                      size: 54,
                                      color: Colors.white70,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Find nearby verified masjids, follow your local mosques, and receive timely Jamaat reminders.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                          color: Colors.white54,
                                        ),
                                      ),
                                      onPressed: _initVideo,
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: const Text('Retry Video'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : (!_initialized || ctrl == null)
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                )
                              : GestureDetector(
                                  onTap: () {
                                    if (isPlaying) {
                                      ctrl.pause();
                                    } else {
                                      ctrl.play();
                                    }
                                  },
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Center(
                                        child: AspectRatio(
                                          aspectRatio:
                                              ctrl.value.aspectRatio > 0
                                                  ? ctrl.value.aspectRatio
                                                  : 9 / 16,
                                          child: VideoPlayer(ctrl),
                                        ),
                                      ),
                                      if (!isPlaying)
                                        Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: AppColors.primarySage
                                                .withValues(alpha: 0.92),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.play_arrow_rounded,
                                            color: Colors.white,
                                            size: 38,
                                          ),
                                        ),
                                      Positioned(
                                        top: 12,
                                        right: 12,
                                        child: IconButton.filledTonal(
                                          style: IconButton.styleFrom(
                                            backgroundColor: Colors.black54,
                                            foregroundColor: Colors.white,
                                          ),
                                          icon: Icon(
                                            _muted
                                                ? Icons.volume_off_rounded
                                                : Icons.volume_up_rounded,
                                          ),
                                          onPressed: () {
                                            setState(() => _muted = !_muted);
                                            ctrl.setVolume(_muted ? 0.0 : 1.0);
                                          },
                                        ),
                                      ),
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: VideoProgressIndicator(
                                          ctrl,
                                          allowScrubbing: true,
                                          colors: const VideoProgressColors(
                                            playedColor: AppColors.primarySage,
                                            bufferedColor: Colors.white38,
                                            backgroundColor: Colors.white24,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primarySage,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      onPressed: _finish,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: Text(
                        widget.isReplay ? 'Done' : 'Continue to App',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
