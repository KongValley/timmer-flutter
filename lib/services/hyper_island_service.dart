import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/timer_snapshot.dart';

enum LiveIslandAction {
  pause,
  resume,
  nextStep,
  finishEarly;

  static LiveIslandAction? fromWireName(String? value) {
    switch (value) {
      case 'pause':
        return LiveIslandAction.pause;
      case 'resume':
        return LiveIslandAction.resume;
      case 'nextStep':
        return LiveIslandAction.nextStep;
      case 'finishEarly':
        return LiveIslandAction.finishEarly;
      default:
        return null;
    }
  }
}

@immutable
class LiveIslandCapabilities {
  const LiveIslandCapabilities({
    this.isXiaomi = false,
    this.isSupported = false,
    this.androidSdk = 0,
    this.hyperOsVersion = '',
    this.focusProtocolVersion = 0,
    this.isIslandFeatureEnabled = false,
    this.canShowFocus = false,
    this.canPostPromoted = false,
    this.hasPostNotificationsPermission = false,
    this.lastHasPromotableCharacteristics = false,
    this.lastMiuiFocusAttached = false,
  });

  final bool isXiaomi;
  final bool isSupported;
  final int androidSdk;
  final String hyperOsVersion;
  final int focusProtocolVersion;
  final bool isIslandFeatureEnabled;
  final bool canShowFocus;
  final bool canPostPromoted;
  final bool hasPostNotificationsPermission;
  final bool lastHasPromotableCharacteristics;
  final bool lastMiuiFocusAttached;

  factory LiveIslandCapabilities.fromMap(Map<Object?, Object?> map) {
    return LiveIslandCapabilities(
      isXiaomi: map['isXiaomi'] as bool? ?? false,
      isSupported: map['isSupported'] as bool? ?? false,
      androidSdk: (map['androidSdk'] as num?)?.toInt() ?? 0,
      hyperOsVersion: map['hyperOsVersion'] as String? ?? '',
      focusProtocolVersion:
          (map['focusProtocolVersion'] as num?)?.toInt() ?? 0,
      isIslandFeatureEnabled:
          map['isIslandFeatureEnabled'] as bool? ?? false,
      canShowFocus: map['canShowFocus'] as bool? ?? false,
      canPostPromoted: map['canPostPromoted'] as bool? ?? false,
      hasPostNotificationsPermission:
          map['hasPostNotificationsPermission'] as bool? ?? false,
      lastHasPromotableCharacteristics:
          map['lastHasPromotableCharacteristics'] as bool? ?? false,
      lastMiuiFocusAttached: map['lastMiuiFocusAttached'] as bool? ?? false,
    );
  }
}

@immutable
class LiveIslandState {
  const LiveIslandState({
    required this.enabled,
    required this.state,
    required this.title,
    this.note = '',
    this.isShuttle = false,
    this.isQuickRest = false,
    this.canCompleteEarly = false,
    this.activePhaseTitle = '',
    this.nextPhaseTitle = '',
    this.nextPhaseDurationSeconds = 0,
    this.currentRound = 1,
    this.shuttleLoopCount = 0,
    this.currentStepIndex = 0,
    this.stepCount = 0,
    this.stepDurationsSeconds = const [],
    this.plannedSeconds = 60,
    this.remainingMs = 60000,
    this.targetEndEpochMs = 0,
    this.totalElapsedSeconds = 0,
    this.progress = 1.0,
  });

  final bool enabled;
  final TimerRunState state;
  final String title;
  final String note;
  final bool isShuttle;
  final bool isQuickRest;
  final bool canCompleteEarly;
  final String activePhaseTitle;
  final String nextPhaseTitle;
  final int nextPhaseDurationSeconds;
  final int currentRound;
  final int shuttleLoopCount;
  final int currentStepIndex;
  final int stepCount;
  final List<int> stepDurationsSeconds;
  final int plannedSeconds;
  final int remainingMs;
  final int targetEndEpochMs;
  final int totalElapsedSeconds;
  final double progress;

  Map<String, Object?> toMap() {
    return {
      'enabled': enabled,
      'state': state.name,
      'title': title,
      'note': note,
      'isShuttle': isShuttle,
      'isQuickRest': isQuickRest,
      'canCompleteEarly': canCompleteEarly,
      'activePhaseTitle': activePhaseTitle,
      'nextPhaseTitle': nextPhaseTitle,
      'nextPhaseDurationSeconds': nextPhaseDurationSeconds,
      'currentRound': currentRound,
      'shuttleLoopCount': shuttleLoopCount,
      'currentStepIndex': currentStepIndex,
      'stepCount': stepCount,
      'stepDurationsSeconds': stepDurationsSeconds,
      'plannedSeconds': plannedSeconds,
      'remainingMs': remainingMs,
      'targetEndEpochMs': targetEndEpochMs,
      'totalElapsedSeconds': totalElapsedSeconds,
      'progress': progress,
    };
  }
}

abstract class LiveIslandService {
  Stream<LiveIslandAction> get actions;
  Future<LiveIslandCapabilities> getCapabilities();
  Future<bool> requestNotificationPermission();
  Future<void> openNotificationSettings();
  Future<void> syncState(LiveIslandState state);
  Future<LiveIslandAction?> consumePendingAction();
  Future<void> cancel();
  void dispose();
}

/// Default platform implementation that bridges live workout state to Android
/// (Xiaomi HyperOS Super Island & Android 16 Promoted Ongoing notifications).
class MethodChannelLiveIslandService implements LiveIslandService {
  MethodChannelLiveIslandService();

  static const MethodChannel _channel = MethodChannel(
    'com.kongvalley.sportcheckin/live_island',
  );

  final StreamController<LiveIslandAction> _actionController =
      StreamController<LiveIslandAction>.broadcast();
  bool _handlerRegistered = false;
  bool _disposed = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _ensureMethodCallHandler() {
    if (_handlerRegistered || _disposed || !_isAndroid) return;
    try {
      _channel.setMethodCallHandler(_handlePlatformCall);
      _handlerRegistered = true;
    } catch (_) {}
  }

  @override
  Stream<LiveIslandAction> get actions => _actionController.stream;

  Future<void> _handlePlatformCall(MethodCall call) async {
    if (_disposed || call.method != 'onIslandAction') return;
    final action = LiveIslandAction.fromWireName(call.arguments as String?);
    if (action != null && !_actionController.isClosed) {
      _actionController.add(action);
    }
  }

  @override
  Future<LiveIslandCapabilities> getCapabilities() async {
    if (!_isAndroid) return const LiveIslandCapabilities();
    _ensureMethodCallHandler();
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'getCapabilities',
      );
      if (result != null) {
        return LiveIslandCapabilities.fromMap(result);
      }
    } catch (_) {}
    return const LiveIslandCapabilities();
  }

  @override
  Future<bool> requestNotificationPermission() async {
    if (!_isAndroid) return false;
    _ensureMethodCallHandler();
    try {
      return await _channel.invokeMethod<bool>(
            'requestNotificationPermission',
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    _ensureMethodCallHandler();
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  @override
  Future<void> syncState(LiveIslandState state) async {
    if (!_isAndroid) return;
    _ensureMethodCallHandler();
    try {
      await _channel.invokeMethod<Object?>('syncTimer', state.toMap());
    } catch (_) {}
  }

  @override
  Future<LiveIslandAction?> consumePendingAction() async {
    if (!_isAndroid) return null;
    _ensureMethodCallHandler();
    try {
      final raw = await _channel.invokeMethod<String?>('consumePendingAction');
      return LiveIslandAction.fromWireName(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> cancel() async {
    if (!_isAndroid) return;
    _ensureMethodCallHandler();
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_handlerRegistered && _isAndroid) {
      try {
        _channel.setMethodCallHandler(null);
      } catch (_) {}
    }
    unawaited(_actionController.close());
  }
}
