import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'screens/shell/main_shell.dart';
import 'screens/splash/splash_screen.dart';
import 'services/windows_video_init.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ensureWindowsVideoPlayerRegistered();

  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.anonKey,
      );
    } catch (e) {
      debugPrint('Supabase init error: $e');
    }
  } else {
    debugPrint(
      'SupabaseConfig missing env defines. Run with: --dart-define-from-file=.env.json',
    );
  }

  runApp(const JomlaApp());
}

class JomlaApp extends StatefulWidget {
  const JomlaApp({super.key});

  @override
  State<JomlaApp> createState() => _JomlaAppState();
}

class _JomlaAppState extends State<JomlaApp> {
  bool _showSplash = true;
  int _splashKey = 0;

  void _replaySplash() {
    setState(() {
      _splashKey++;
      _showSplash = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>(
      create: (_) => AppState()..initialize(),
      child: MaterialApp(
        title: 'جُملة — Jomla.jo',
        debugShowCheckedModeBanner: false,
        theme: JomlaTheme.lightTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [
          Locale('ar'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        builder: (context, child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          transitionBuilder: (child, animation) =>
              FadeTransition(opacity: animation, child: child),
          child: _showSplash
              ? SplashScreen(
                  key: ValueKey('splash-$_splashKey'),
                  onFinished: () => setState(() => _showSplash = false),
                )
              : MainShell(
                  key: const ValueKey('main-shell'),
                  onReplaySplash: _replaySplash,
                ),
        ),
      ),
    );
  }
}
