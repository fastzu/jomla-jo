import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/security_validator.dart';
import '../models/ad_banner.dart';
import 'ad_video_player.dart';

/// Multi-slide Image & Video Ad Banner Carousel:
/// - Completely hidden (`SizedBox.shrink()`) when disabled or empty.
/// - Auto-advances every `ad.durationSeconds` (default 10s) using a lightweight
///   `ValueNotifier` so ONLY the tiny 3.5px progress bar repaints (zero UI lag!).
/// - Supports manual swipe (mobile/touch) AND arrow navigation (web/desktop), resetting the timer on manual change.
class AdBannerCarousel extends StatefulWidget {
  final bool enabled;
  final bool isVisible;
  final List<AdBannerModel> ads;

  const AdBannerCarousel({
    super.key,
    required this.enabled,
    this.isVisible = true,
    required this.ads,
  });

  @override
  State<AdBannerCarousel> createState() => _AdBannerCarouselState();
}

class _AdBannerCarouselState extends State<AdBannerCarousel> {
  final PageController _pageController = PageController();
  final ValueNotifier<double> _progressNotifier = ValueNotifier<double>(0.0);
  Timer? _tickTimer;
  int _currentIndex = 0;
  double _elapsedMs = 0;

  static const int _tickMs = 100;

  @override
  void initState() {
    super.initState();
    _restartAutoScrollTimer();
  }

  @override
  void didUpdateWidget(covariant AdBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.ads.length != widget.ads.length ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.isVisible != widget.isVisible) {
      if (_currentIndex >= widget.ads.length) {
        _currentIndex = 0;
        if (_pageController.hasClients && widget.ads.isNotEmpty) {
          _pageController.jumpToPage(0);
        }
      }
      _restartAutoScrollTimer();
    }
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _progressNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _restartAutoScrollTimer() {
    _tickTimer?.cancel();
    _elapsedMs = 0;
    _progressNotifier.value = widget.ads.length <= 1 ? 1.0 : 0.0;
    if (!widget.enabled || !widget.isVisible || widget.ads.length <= 1) return;

    _tickTimer = Timer.periodic(
      const Duration(milliseconds: _tickMs),
      (_) {
        if (!mounted || widget.ads.length <= 1) return;
        final safeIdx = _currentIndex.clamp(0, widget.ads.length - 1);
        final durationMs =
            (widget.ads[safeIdx].durationSeconds.clamp(3, 60)) * 1000.0;
        _elapsedMs += _tickMs;
        if (_elapsedMs >= durationMs) {
          _elapsedMs = 0;
          _progressNotifier.value = 0.0;
          final nextPage = (safeIdx + 1) % widget.ads.length;
          if (_pageController.hasClients) {
            _pageController.animateToPage(
              nextPage,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
            );
          }
        } else {
          // Only notifies the tiny top progress bar — zero full-widget rebuilds!
          _progressNotifier.value = (_elapsedMs / durationMs).clamp(0.0, 1.0);
        }
      },
    );
  }

  void _goToPage(int target) {
    if (widget.ads.isEmpty || !_pageController.hasClients) return;
    final wrapped =
        (target % widget.ads.length + widget.ads.length) % widget.ads.length;
    _elapsedMs = 0;
    _progressNotifier.value = 0.0;
    _pageController.animateToPage(
      wrapped,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openAdLink(AdBannerModel ad) async {
    if (!SecurityValidator.isSafeHttpsUrl(ad.linkUrl)) return;
    await launchUrl(
      Uri.parse(ad.linkUrl!),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || widget.ads.isEmpty) {
      return const SizedBox.shrink();
    }

    final ads = widget.ads;
    final safeIdx = _currentIndex.clamp(0, ads.length - 1);
    final currentAd = ads[safeIdx];

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = (constraints.maxWidth - 32).clamp(260.0, 1400.0);
        final isWide = constraints.maxWidth >= 700;
        // Mobile: exact 16:9 (matches 1920x1080 / 1280x720 with zero crop).
        // Desktop/Web: balanced wide banner (~2.6:1, clamped 260..340px).
        final bannerHeight = isWide
            ? (availableWidth / 2.6).clamp(260.0, 340.0)
            : (availableWidth / (16 / 9)).clamp(175.0, 260.0);

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height: bannerHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        itemCount: ads.length,
                        onPageChanged: (index) {
                          _elapsedMs = 0;
                          _progressNotifier.value = 0.0;
                          setState(() {
                            _currentIndex = index;
                          });
                        },
                        itemBuilder: (context, index) {
                          final ad = ads[index];
                          return GestureDetector(
                            onTap: ad.linkUrl != null && ad.linkUrl!.isNotEmpty
                                ? () => _openAdLink(ad)
                                : null,
                            child: _AdSlideContent(
                              key: ValueKey(ad.id),
                              ad: ad,
                              isActiveSlide: widget.isVisible && index == safeIdx,
                            ),
                          );
                        },
                      ),

                      // Top subtle progress bars (rebuilds ONLY this bar via ValueListenableBuilder)
                      if (ads.length > 1)
                        Positioned(
                          top: 10,
                          left: 14,
                          right: 14,
                          child: ValueListenableBuilder<double>(
                            valueListenable: _progressNotifier,
                            builder: (_, progress, _) => Row(
                              children: List.generate(ads.length, (i) {
                                final barValue = i < safeIdx
                                    ? 1.0
                                    : i == safeIdx
                                        ? progress
                                        : 0.0;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 2.5),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: barValue,
                                        minHeight: 3.5,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.32),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                          Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),

                      // "إعلان" badge
                      Positioned(
                        top: ads.length > 1 ? 20 : 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: JomlaColors.navyDark.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                currentAd.isVideo
                                    ? Icons.play_circle_filled_rounded
                                    : Icons.campaign_rounded,
                                color: JomlaColors.skyBlue,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                currentAd.isVideo ? 'إعلان فيديو' : 'إعلان مميز',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Optional title & link CTA overlay at bottom
                      if (currentAd.title.isNotEmpty ||
                          (currentAd.linkUrl != null &&
                              currentAd.linkUrl!.isNotEmpty))
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.72),
                                ],
                              ),
                            ),
                            child: Row(
                              children: [
                                if (currentAd.title.isNotEmpty)
                                  Expanded(
                                    child: Text(
                                      currentAd.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                  )
                                else
                                  const Spacer(),
                                if (SecurityValidator.isSafeHttpsUrl(
                                    currentAd.linkUrl))
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'التفاصيل',
                                          style: TextStyle(
                                            color: JomlaColors.navyDark,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        SizedBox(width: 4),
                                        Icon(
                                          Icons.open_in_new_rounded,
                                          size: 13,
                                          color: JomlaColors.oceanBlue,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                      // Manual Next / Prev arrows for easy scrolling on web & desktop
                      if (ads.length > 1 && isWide) ...[
                        Positioned(
                          right: 10,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _NavArrowButton(
                              icon: Icons.chevron_left_rounded,
                              onTap: () => _goToPage(safeIdx - 1),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _NavArrowButton(
                              icon: Icons.chevron_right_rounded,
                              onTap: () => _goToPage(safeIdx + 1),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (ads.length > 1) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(ads.length, (i) {
                    final active = i == safeIdx;
                    return GestureDetector(
                      onTap: () => _goToPage(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: active ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: active
                              ? JomlaColors.oceanBlue
                              : JomlaColors.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _NavArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _NavArrowButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _AdSlideContent extends StatelessWidget {
  final AdBannerModel ad;
  final bool isActiveSlide;

  const _AdSlideContent({
    super.key,
    required this.ad,
    required this.isActiveSlide,
  });

  @override
  Widget build(BuildContext context) {
    if (ad.isVideo) {
      return AdVideoPlayer(
        url: ad.mediaUrl,
        title: ad.title,
        isActiveSlide: isActiveSlide,
      );
    }

    // Image Ad Slide
    return Image.network(
      ad.mediaUrl,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: JomlaColors.iceTint,
          child: const Center(
            child: CircularProgressIndicator(color: JomlaColors.oceanBlue),
          ),
        );
      },
      errorBuilder: (context, error, stack) {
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
                  Icons.campaign_rounded,
                  size: 42,
                  color: Colors.white,
                ),
                if (ad.title.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    ad.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
