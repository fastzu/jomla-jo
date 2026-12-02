import 'package:supabase_flutter/supabase_flutter.dart';

/// Web stub — Web handles OAuth redirects natively via `Uri.base.origin`.
Future<bool> signInWithDesktopLoopbackOAuth({
  required SupabaseClient client,
  required OAuthProvider provider,
}) async {
  return client.auth.signInWithOAuth(
    provider,
    redirectTo: Uri.base.origin,
    authScreenLaunchMode: LaunchMode.platformDefault,
  );
}
