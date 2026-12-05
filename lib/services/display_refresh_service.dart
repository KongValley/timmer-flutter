import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// User-selectable in-app refresh rate strategy (for OEM "Follow app settings"
/// schedulers such as Xiaomi HyperOS, Android 15/16 ARR, and high-Hz panels).
enum DisplayRefreshMode {
  highest(
    label: '120Hz+ 高刷',
    shortLabel: '最高高刷',
    description: '始终申请屏幕支持的最高刷新率（120Hz / 144Hz+），并关闭系统降帧均衡限制',
  ),
  adaptive(
    label: '智能自适应',
    shortLabel: '智能高刷',
    description: '交互与滚动拉高至最高刷新率，静态界面交由系统动态降频省电',
  ),
  standard(
    label: '60Hz 节能',
    shortLabel: '60Hz 节能',
    description: '锁定 60Hz 标准刷新率，适合长时间续航优先场景',
  );

  const DisplayRefreshMode({
    required this.label,
    required this.shortLabel,
    required this.description,
  });

  final String label;
  final String shortLabel;
  final String description;

  static DisplayRefreshMode fromWire(String? raw) {
    return DisplayRefreshMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => DisplayRefreshMode.highest,
    );
  }
}

@immutable
class DisplayRefreshInfo {
  const DisplayRefreshInfo({
    this.mode = DisplayRefreshMode.highest,
    this.currentRefreshRate = 0,
    this.targetRefreshRate = 0,
    this.maxSupportedRefreshRate = 0,
    this.activeModeId = 0,
    this.preferredModeId = 0,
    this.supportedRefreshRates = const [],
  });

  final DisplayRefreshMode mode;
  final double currentRefreshRate;
  final double targetRefreshRate;
  final double maxSupportedRefreshRate;
  final int activeModeId;
  final int preferredModeId;
  final List<double> supportedRefreshRates;

  bool get supportsHighRefresh => maxSupportedRefreshRate >= 119.0;

  factory DisplayRefreshInfo.fromMap(Map<Object?, Object?> map) {
    final rawRates = map['supportedRefreshRates'];
    final rates = rawRates is List
        ? rawRates
              .whereType<num>()
              .map((n) => n.toDouble())
              .toList(growable: false)
        : const <double>[];
    return DisplayRefreshInfo(
      mode: DisplayRefreshMode.fromWire(map['mode'] as String?),
      currentRefreshRate:
          (map['currentRefreshRate'] as num?)?.toDouble() ?? 0,
      targetRefreshRate: (map['targetRefreshRate'] as num?)?.toDouble() ?? 0,
      maxSupportedRefreshRate:
          (map['maxSupportedRefreshRate'] as num?)?.toDouble() ?? 0,
      activeModeId: (map['activeModeId'] as num?)?.toInt() ?? 0,
      preferredModeId: (map['preferredModeId'] as num?)?.toInt() ?? 0,
      supportedRefreshRates: rates,
    );
  }
}

abstract class DisplayRefreshService {
  Future<DisplayRefreshInfo> setRefreshMode(DisplayRefreshMode mode);
  Future<DisplayRefreshInfo> getDisplayInfo();
  Future<void> openDisplaySettings();
}

class MethodChannelDisplayRefreshService implements DisplayRefreshService {
  MethodChannelDisplayRefreshService();

  static const MethodChannel _channel = MethodChannel(
    'com.kongvalley.sportcheckin/display',
  );

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<DisplayRefreshInfo> setRefreshMode(DisplayRefreshMode mode) async {
    if (!_isAndroid) {
      return DisplayRefreshInfo(mode: mode);
    }
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'setRefreshMode',
        {'mode': mode.name},
      );
      if (result == null) return DisplayRefreshInfo(mode: mode);
      return DisplayRefreshInfo.fromMap(result);
    } catch (_) {
      return DisplayRefreshInfo(mode: mode);
    }
  }

  @override
  Future<DisplayRefreshInfo> getDisplayInfo() async {
    if (!_isAndroid) {
      return const DisplayRefreshInfo();
    }
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'getDisplayRefreshInfo',
      );
      if (result == null) return const DisplayRefreshInfo();
      return DisplayRefreshInfo.fromMap(result);
    } catch (_) {
      return const DisplayRefreshInfo();
    }
  }

  @override
  Future<void> openDisplaySettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openDisplaySettings');
    } catch (_) {
      // Ignore on unsupported hosts.
    }
  }
}
