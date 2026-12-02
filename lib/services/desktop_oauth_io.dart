import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Handles OAuth login on Windows/macOS/Linux Desktop by starting a temporary
/// local HTTP callback listener on `http://localhost:3000` (matching Supabase's
/// default Site URL), exchanging the PKCE `?code=` for a live session, and
/// showing a clean Arabic confirmation page in the browser.
Future<bool> signInWithDesktopLoopbackOAuth({
  required SupabaseClient client,
  required OAuthProvider provider,
}) async {
  // Mobile platforms (Android / iOS) use native custom-scheme deep links.
  if (Platform.isAndroid || Platform.isIOS) {
    return client.auth.signInWithOAuth(
      provider,
      redirectTo: 'jo.jomla.app://login-callback',
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  HttpServer? server;
  try {
    // Prefer port 3000 so it works immediately with Supabase's default Site URL
    // (http://localhost:3000) even before adding extra redirect URLs.
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 3000);
    } catch (_) {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }

    final callbackUrl = 'http://localhost:${server.port}';

    // Listen in the background for the OAuth redirect from Google -> Supabase -> localhost
    unawaited(_awaitCallbackAndExchange(server, client));

    final launched = await client.auth.signInWithOAuth(
      provider,
      redirectTo: callbackUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
    if (!launched) {
      await server.close(force: true);
    }
    return launched;
  } catch (e) {
    if (kDebugMode) debugPrint('Desktop loopback OAuth error: $e');
    await server?.close(force: true);
    rethrow;
  }
}

Future<void> _awaitCallbackAndExchange(
  HttpServer server,
  SupabaseClient client,
) async {
  try {
    await for (final request in server.timeout(const Duration(minutes: 5))) {
      final code = request.uri.queryParameters['code'];
      final errorDesc = request.uri.queryParameters['error_description'] ??
          request.uri.queryParameters['error'];

      if (code != null && code.isNotEmpty) {
        try {
          await client.auth.exchangeCodeForSession(code);
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.html
            ..write(_successHtml);
          await request.response.close();
          break;
        } catch (e) {
          if (kDebugMode) debugPrint('exchangeCodeForSession error: $e');
          request.response
            ..statusCode = HttpStatus.badRequest
            ..headers.contentType = ContentType.html
            ..write(_errorHtml('تعذر إكمال جلسة تسجيل الدخول. أعد المحاولة من التطبيق.'));
          await request.response.close();
          break;
        }
      } else if (errorDesc != null && errorDesc.isNotEmpty) {
        request.response
          ..statusCode = HttpStatus.badRequest
          ..headers.contentType = ContentType.html
          ..write(_errorHtml('تم إلغاء تسجيل الدخول عبر جوجل.'));
        await request.response.close();
        break;
      } else {
        // Ignore favicon.ico or unrelated requests while waiting for ?code=
        request.response
          ..statusCode = HttpStatus.notFound
          ..write('Not found');
        await request.response.close();
      }
    }
  } catch (e) {
    if (kDebugMode) debugPrint('OAuth loopback listener ended: $e');
  } finally {
    await server.close(force: true);
  }
}

const String _successHtml = '''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>تم تسجيل الدخول — جُملة (Jomla.jo)</title>
  <style>
    body { font-family: Tahoma, Arial, sans-serif; background: #F0F6FA; color: #0B2545; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; }
    .card { background: #fff; border-radius: 20px; padding: 34px 40px; text-align: center; box-shadow: 0 12px 30px rgba(11,37,69,.1); max-width: 420px; }
    .icon { font-size: 52px; margin-bottom: 10px; }
    h1 { font-size: 21px; margin: 0 0 10px; color: #0B2545; }
    p { font-size: 14px; color: #4A607A; line-height: 1.6; margin: 0; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">✅</div>
    <h1>تم تسجيل الدخول بنجاح في جُملة!</h1>
    <p>يمكنك إغلاق هذه الصفحة الآن والعودة إلى تطبيق <strong>Jomla.jo</strong>.</p>
  </div>
</body>
</html>
''';

String _errorHtml(String msg) => '''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
  <meta charset="utf-8" />
  <title>خطأ تسجيل الدخول — جُملة</title>
  <style>
    body { font-family: Tahoma, Arial, sans-serif; background: #FFF5F5; color: #7F1D1D; display: flex; align-items: center; justify-content: center; height: 100vh; margin: 0; }
    .card { background: #fff; border-radius: 20px; padding: 34px 40px; text-align: center; box-shadow: 0 12px 30px rgba(0,0,0,.08); max-width: 420px; }
    h1 { font-size: 20px; margin: 0 0 10px; }
    p { font-size: 14px; line-height: 1.6; margin: 0; }
  </style>
</head>
<body>
  <div class="card">
    <h1>⚠️ تعذر تسجيل الدخول</h1>
    <p>$msg</p>
  </div>
</body>
</html>
''';
