import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';

/// Layered animated splash screen faithfully recreating the jomla.jo box-opening animation.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const SplashScreen({super.key, required this.onFinished});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  // Phase 1: Closed box entrance
  late final Animation<double> _boxScale;
  late final Animation<double> _boxOpacity;

  // Phase 2: Tape peels away & lid opens
  late final Animation<double> _tapeFade;
  late final Animation<Offset> _tapeSlide;
  late final Animation<double> _lidFade;
  late final Animation<double> _insideFade;

  // Phase 3: 4 Flaps unfold outward
  late final Animation<double> _flapsProgress;

  // Phase 4: 3 Wholesale items pop out of the box (staggered)
  late final Animation<double> _bottlePop;
  late final Animation<double> _boxItemPop;
  late final Animation<double> _circlePop;

  // Phase 5: Wordmark reveals & composition settles
  late final Animation<double> _wordmarkOpacity;
  late final Animation<double> _wordmarkSlideY;
  late final Animation<double> _compositionLift;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2700),
    );

    _boxScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.22, curve: Curves.easeOutBack),
      ),
    );
    _boxOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.14, curve: Curves.easeOut),
      ),
    );

    _tapeFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.20, 0.33, curve: Curves.easeIn),
      ),
    );
    _tapeSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0.14, -0.18),
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.18, 0.33, curve: Curves.easeInCubic),
      ),
    );

    _lidFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.28, 0.40, curve: Curves.easeOut),
      ),
    );

    _insideFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.27, 0.42, curve: Curves.easeOut),
      ),
    );

    _flapsProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.30, 0.54, curve: Curves.easeOutBack),
      ),
    );

    _bottlePop = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.44, 0.68, curve: Curves.easeOutBack),
      ),
    );
    _boxItemPop = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.51, 0.75, curve: Curves.easeOutBack),
      ),
    );
    _circlePop = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.58, 0.81, curve: Curves.easeOutBack),
      ),
    );

    _wordmarkOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.70, 0.88, curve: Curves.easeOut),
      ),
    );
    _wordmarkSlideY = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.70, 0.90, curve: Curves.easeOutCubic),
      ),
    );
    _compositionLift = Tween<double>(begin: 14.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.66, 0.90, curve: Curves.easeOutCubic),
      ),
    );

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        Future.delayed(const Duration(milliseconds: 550), _finish);
      }
    });

    _controller.forward();
  }

  void _finish() {
    if (_navigated || !mounted) return;
    _navigated = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _layer(String name, {double size = 195}) {
    return Image.asset(
      'assets/logo/$name',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }

  @override
  Widget build(BuildContext context) {
    const double boxSize = 195;

    return GestureDetector(
      onTap: _finish,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final flapVal = _flapsProgress.value;
              final flapOpacity = flapVal.clamp(0.0, 1.0);

              final bottleVal = _bottlePop.value;
              final boxItemVal = _boxItemPop.value;
              final circleVal = _circlePop.value;

              return Transform.translate(
                offset: Offset(0, _compositionLift.value),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: _boxOpacity.value,
                      child: Transform.scale(
                        scale: _boxScale.value,
                        child: SizedBox(
                          width: boxSize,
                          height: boxSize,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              // 1. Back-left flap unfolding outward
                              if (flapOpacity > 0.01)
                                Opacity(
                                  opacity: flapOpacity,
                                  child: Transform.translate(
                                    offset: Offset(
                                      14 * (1 - flapVal),
                                      14 * (1 - flapVal),
                                    ),
                                    child: Transform.scale(
                                      scale: 0.65 + 0.35 * flapVal,
                                      alignment: Alignment.center,
                                      child: _layer('flap_back_left.png'),
                                    ),
                                  ),
                                ),

                              // 2. Back-right flap unfolding outward
                              if (flapOpacity > 0.01)
                                Opacity(
                                  opacity: flapOpacity,
                                  child: Transform.translate(
                                    offset: Offset(
                                      -14 * (1 - flapVal),
                                      14 * (1 - flapVal),
                                    ),
                                    child: Transform.scale(
                                      scale: 0.65 + 0.35 * flapVal,
                                      alignment: Alignment.center,
                                      child: _layer('flap_back_right.png'),
                                    ),
                                  ),
                                ),

                              // 3. Dark blue box interior
                              if (_insideFade.value > 0.01)
                                Opacity(
                                  opacity: _insideFade.value,
                                  child: _layer('box_inside.png'),
                                ),

                              // 4a. Item: Dark navy bottle popping up
                              if (bottleVal > 0.01)
                                Opacity(
                                  opacity: bottleVal.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, 42 * (1 - bottleVal)),
                                    child: Transform.scale(
                                      scale: 0.72 + 0.28 * bottleVal,
                                      child: _layer('item_bottle.png'),
                                    ),
                                  ),
                                ),

                              // 4b. Item: Ocean blue rounded box popping up
                              if (boxItemVal > 0.01)
                                Opacity(
                                  opacity: boxItemVal.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, 40 * (1 - boxItemVal)),
                                    child: Transform.scale(
                                      scale: 0.72 + 0.28 * boxItemVal,
                                      child: _layer('item_box.png'),
                                    ),
                                  ),
                                ),

                              // 4c. Item: Light sky circle popping up
                              if (circleVal > 0.01)
                                Opacity(
                                  opacity: circleVal.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(
                                      -12 * (1 - circleVal),
                                      34 * (1 - circleVal),
                                    ),
                                    child: Transform.scale(
                                      scale: 0.45 + 0.55 * circleVal,
                                      child: _layer('item_circle.png'),
                                    ),
                                  ),
                                ),

                              // 5. Box front-left & front-right walls (always on top of item bottoms)
                              _layer('body_left.png'),
                              _layer('body_right.png'),

                              // 6. Closed lid (fades away as flaps open)
                              if (_lidFade.value > 0.01)
                                Opacity(
                                  opacity: _lidFade.value,
                                  child: _layer('lid_closed.png'),
                                ),

                              // 7. Sealing tape peeling away
                              if (_tapeFade.value > 0.01)
                                Opacity(
                                  opacity: _tapeFade.value,
                                  child: FractionalTranslation(
                                    translation: _tapeSlide.value,
                                    child: _layer('tape.png'),
                                  ),
                                ),

                              // 8. Front-left flap unfolding forward
                              if (flapOpacity > 0.01)
                                Opacity(
                                  opacity: flapOpacity,
                                  child: Transform.translate(
                                    offset: Offset(
                                      12 * (1 - flapVal),
                                      -12 * (1 - flapVal),
                                    ),
                                    child: Transform.scale(
                                      scale: 0.7 + 0.3 * flapVal,
                                      alignment: Alignment.center,
                                      child: _layer('flap_front_left.png'),
                                    ),
                                  ),
                                ),

                              // 9. Front-right flap unfolding forward
                              if (flapOpacity > 0.01)
                                Opacity(
                                  opacity: flapOpacity,
                                  child: Transform.translate(
                                    offset: Offset(
                                      -12 * (1 - flapVal),
                                      -12 * (1 - flapVal),
                                    ),
                                    child: Transform.scale(
                                      scale: 0.7 + 0.3 * flapVal,
                                      alignment: Alignment.center,
                                      child: _layer('flap_front_right.png'),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 10. jomla.jo Wordmark
                    Opacity(
                      opacity: _wordmarkOpacity.value,
                      child: Transform.translate(
                        offset: Offset(0, _wordmarkSlideY.value),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/logo/wordmark.png',
                              width: 170,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'منصة الجملة الأردنية B2B',
                              style: TextStyle(
                                color: JomlaColors.textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
