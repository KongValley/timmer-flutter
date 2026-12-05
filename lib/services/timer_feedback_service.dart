import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract class TimerFeedbackService {
  Future<void> playCompletionAlert();
  Future<void> stopCompletionAlert();
  Future<void> triggerTapFeedback();
}

class PlatformTimerFeedbackService implements TimerFeedbackService {
  static const MethodChannel _channel = MethodChannel(
    'com.kongvalley.sportcheckin/alert',
  );

  @override
  Future<void> playCompletionAlert() async {
    if (kIsWeb) return;

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await HapticFeedback.heavyImpact();
      } catch (_) {}
      try {
        await _channel.invokeMethod<void>('playAlert');
      } catch (_) {}
      return;
    }

    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
  }

  @override
  Future<void> stopCompletionAlert() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod<void>('stopAlert');
      } catch (_) {}
    }
  }

  @override
  Future<void> triggerTapFeedback() async {
    if (kIsWeb) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await HapticFeedback.selectionClick();
      } catch (_) {}
    }
  }
}
