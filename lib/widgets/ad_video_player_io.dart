import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_win/video_player_win.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/security_validator.dart';

/// Native inline autoplaying video banner for iOS, Android, macOS, and Windows Desktop:
/// - Windows: uses `WinVideoPlayerController` directly (bypasses `VideoPlayerPlatform.init()`).
/// - iOS / Android / macOS: uses official `VideoPlayerController` (AVPlayer / ExoPlayer).
class AdVideoPlayer extends StatefulWidget {
  final String url;
  final String title;
  final bool isActiveSlide;

  const AdVideoPlayer({
    super.key,
    required this.url,
    required this.title,
    required this.isActiveSlide,
  });

  @override
  State<AdVideoPlayer> createState() => _AdVideoPlayerState();
}

class _AdVideoPlayerState extends State<AdVideoPlayer> {
  VideoPlayerController? _stdCtrl;
  WinVideoPlayerController? _winCtrl;

  bool _ready = false;
  bool _hasError = false;
  bool _muted = true;

  bool get _isWindows => !kIsWeb && Platform.isWindows;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void didUpdateWidget(covariant AdVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _disposeControllers();
      _ready = false;
      _hasError = false;
      _initVideo();
      return;
    }
    if (!_ready) return;
    if (_isWindows && _winCtrl != null) {
      if (widget.isActiveSlide) {
        _winCtrl!.play();
      } else {
        _winCtrl!.pause();
      }
    } else if (_stdCtrl != null) {
      if (widget.isActiveSlide) {
        _stdCtrl!.play();
      } else {
        _stdCtrl!.pause();
      }
    }
  }

  Future<void> _initVideo() async {
    try {
      final uri = Uri.tryParse(widget.url);
      if (uri == null) {
        if (mounted) setState(() => _hasError = true);
        return;
      }

      if (_isWindows) {
        final ctrl = WinVideoPlayerController.networkUrl(uri);
        _winCtrl = ctrl;
        await ctrl.initialize();
        if (!mounted) return;
        if (!ctrl.value.isInitialized || ctrl.value.hasError) {
          setState(() => _hasError = true);
          return;
        }
        await ctrl.setLooping(true);
        await ctrl.setVolume(0);
        if (widget.isActiveSlide) {
          await ctrl.play();
        }
        if (mounted) {
          setState(() {
            _hasError = false;
            _ready = true;
          });
        }
        return;
      }

      // iOS / Android / macOS
      final ctrl = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _stdCtrl = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(0);
      if (widget.isActiveSlide) {
        await ctrl.play();
      }
      if (mounted) {
        setState(() {
          _hasError = false;
          _ready = true;
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('AdBanner video init error: $e');
      if (mounted) setState(() => _hasError = true);
    }
  }

  void _disposeControllers() {
    _stdCtrl?.dispose();
    _stdCtrl = null;
    _winCtrl?.dispose();
    _winCtrl = null;
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _toggleMute() {
    if (!_ready) return;
    setState(() => _muted = !_muted);
    final vol = _muted ? 0.0 : 1.0;
    if (_isWindows) {
      _winCtrl?.setVolume(vol);
    } else {
      _stdCtrl?.setVolume(vol);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [JomlaColors.navyDark, JomlaColors.oceanBlue],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.play_circle_fill_rounded,
                size: 50,
                color: Colors.white,
              ),
              const SizedBox(height: 8),
              Text(
                widget.title.isNotEmpty
                    ? widget.title
                    : 'فيديو إعلاني من منصة جُملة',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _hasError = false;
                        _ready = false;
                      });
                      _disposeControllers();
                      _initVideo();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('إعادة المحاولة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      if (SecurityValidator.isSafeHttpsUrl(widget.url)) {
                        launchUrl(
                          Uri.parse(widget.url),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('فتح خارجياً'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (!_ready) {
      return Container(
        color: JomlaColors.navyDark,
        child: const Center(
          child: CircularProgressIndicator(color: JomlaColors.skyBlue),
        ),
      );
    }

    final Size vSize = _isWindows
        ? (_winCtrl?.value.size ?? const Size(16, 9))
        : (_stdCtrl?.value.size ?? const Size(16, 9));
    final vWidth = vSize.width > 0 ? vSize.width : 16.0;
    final vHeight = vSize.height > 0 ? vSize.height : 9.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final videoAspect = vWidth / vHeight;
        final containerAspect = constraints.maxHeight > 0
            ? constraints.maxWidth / constraints.maxHeight
            : 16 / 9;
        final fitMode = (containerAspect / videoAspect) > 1.45 ||
                (videoAspect / containerAspect) > 1.45
            ? BoxFit.contain
            : BoxFit.cover;

        final Widget videoWidget = _isWindows
            ? WinVideoPlayer(_winCtrl!, filterQuality: FilterQuality.medium)
            : VideoPlayer(_stdCtrl!);

        return Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF061121), JomlaColors.navyDark],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
            ),
            FittedBox(
              fit: fitMode,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: vWidth,
                height: vHeight,
                child: videoWidget,
              ),
            ),
            Positioned(
              top: 20,
              left: 12,
              child: Material(
                color: Colors.black.withValues(alpha: 0.55),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _toggleMute,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
