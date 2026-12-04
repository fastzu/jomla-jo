import 'dart:ui_web' as ui_web;
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;
import '../core/theme/app_theme.dart';

/// Native HTML5 `<video>` banner player for Flutter Web (Chrome, Safari, Edge).
/// Autoplays immediately with `muted + loop + playsInline` — zero `video_player_web`
/// plugin-registration errors even on Hot Reload / Hot Restart!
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
  static int _viewCounter = 0;
  late final String _viewType;
  late final web.HTMLVideoElement _videoElement;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    _viewCounter++;
    _viewType = 'jomla-ad-video-$_viewCounter';

    final video = web.HTMLVideoElement()
      ..src = widget.url
      ..autoplay = true
      ..muted = true
      ..defaultMuted = true
      ..loop = true
      ..playsInline = true
      ..controls = false
      ..preload = 'auto'
      ..setAttribute('muted', '')
      ..setAttribute('playsinline', '')
      ..setAttribute('webkit-playsinline', '')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'contain'
      ..style.backgroundColor = '#061121'
      ..style.border = 'none'
      ..style.display = 'block'
      ..style.pointerEvents = 'none';

    _videoElement = video;
    video.onCanPlay.listen((_) {
      if (mounted && widget.isActiveSlide) {
        _tryPlay();
      }
    });

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _videoElement,
    );

    if (widget.isActiveSlide) {
      _tryPlay();
    }
  }

  void _tryPlay() {
    try {
      _videoElement.play();
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant AdVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _videoElement.src = widget.url;
      _videoElement.load();
    }
    if (widget.isActiveSlide) {
      _tryPlay();
    } else {
      try {
        _videoElement.pause();
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    try {
      _videoElement.pause();
      _videoElement.removeAttribute('src');
      _videoElement.load();
    } catch (_) {}
    super.dispose();
  }

  void _toggleMute() {
    setState(() {
      _muted = !_muted;
      _videoElement.muted = _muted;
      _videoElement.volume = _muted ? 0.0 : 1.0;
    });
    if (widget.isActiveSlide) {
      _tryPlay();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: JomlaColors.navyDark),
        HtmlElementView(viewType: _viewType),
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
                  _muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
