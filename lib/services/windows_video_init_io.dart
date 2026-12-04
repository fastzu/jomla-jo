import 'dart:io';
import 'package:video_player_win/video_player_win_plugin.dart';

bool _windowsVideoRegistered = false;

/// Guarantees `WindowsVideoPlayer` is registered as `VideoPlayerPlatform.instance`
/// on Windows Desktop (prevents `UnimplementedError: init() has not been implemented`).
void ensureWindowsVideoPlayerRegistered() {
  if (_windowsVideoRegistered || !Platform.isWindows) return;
  try {
    WindowsVideoPlayer.registerWith();
    _windowsVideoRegistered = true;
  } catch (_) {}
}
