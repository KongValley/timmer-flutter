import 'package:flutter/material.dart';

import '../controllers/timer_controller.dart';

/// Displays Xiaomi Super Island / Android 16 Live Update capabilities and notification controls.
class HyperIslandStatusDialog extends StatefulWidget {
  const HyperIslandStatusDialog({
    super.key,
    required this.controller,
  });

  final TimerController controller;

  static Future<void> show(
    BuildContext context,
    TimerController controller,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) => HyperIslandStatusDialog(controller: controller),
    );
  }

  @override
  State<HyperIslandStatusDialog> createState() =>
      _HyperIslandStatusDialogState();
}

class _HyperIslandStatusDialogState extends State<HyperIslandStatusDialog> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshLiveIslandCapabilities();
    widget.controller.refreshDisplayInfo();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final caps = widget.controller.islandCapabilities;
        final refreshInfo = widget.controller.displayRefreshInfo;
        final maxHz = refreshInfo.maxSupportedRefreshRate.round();
        final targetHz = refreshInfo.targetRefreshRate.round();

        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.smart_button_rounded, color: colors.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('小米超级岛 / 实况通知')),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile.adaptive(
                    key: const Key('switch_hyper_island_enabled'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('计时同步上岛与实况通知'),
                    subtitle: const Text(
                      '开始运动或切换往返阶段时，自动在状态栏与超级岛显示倒计时与快捷操作',
                    ),
                    value: widget.controller.hyperIslandEnabled,
                    onChanged: widget.controller.setHyperIslandEnabled,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '当前设备能力检测',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: '系统环境',
                          value: caps.hyperOsVersion.isNotEmpty
                              ? 'HyperOS ${caps.hyperOsVersion} · SDK ${caps.androidSdk}'
                              : 'Android SDK ${caps.androidSdk}',
                          ok: caps.isSupported,
                        ),
                        _StatusRow(
                          label: '超级岛协议',
                          value: caps.focusProtocolVersion > 0
                              ? '协议 v${caps.focusProtocolVersion}${caps.isIslandFeatureEnabled ? ' · 已启用特性' : ''}'
                              : (caps.canPostPromoted ? 'Android 16 实况' : '基础通知降级'),
                          ok: caps.focusProtocolVersion >= 3 ||
                              caps.canPostPromoted,
                        ),
                        _StatusRow(
                          label: '系统通知权限',
                          value: caps.hasPostNotificationsPermission
                              ? '已允许'
                              : '未授权（点击下方授权）',
                          ok: caps.hasPostNotificationsPermission,
                        ),
                        _StatusRow(
                          label: 'Android 16 实况晋升',
                          value: caps.canPostPromoted ? '已就绪' : '系统未开启或不支持',
                          ok: caps.canPostPromoted,
                        ),
                        _StatusRow(
                          label: '小米焦点通知权限',
                          value: caps.canShowFocus
                              ? '已放行（miui.focus）'
                              : '未白名单放行（仍保留实况兼容参数）',
                          ok: caps.canShowFocus,
                        ),
                        _StatusRow(
                          label: '屏幕高刷能力',
                          value: maxHz > 0
                              ? '最高 ${maxHz}Hz · ${widget.controller.displayRefreshMode.label}${targetHz > 0 ? '（申请 ${targetHz}Hz）' : ''}'
                              : widget.controller.displayRefreshMode.label,
                          ok: refreshInfo.supportsHighRefresh || maxHz == 0,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            if (!caps.hasPostNotificationsPermission)
              FilledButton.tonal(
                onPressed: widget.controller.requestLiveIslandPermission,
                child: const Text('授予通知权限'),
              ),
            TextButton.icon(
              onPressed: widget.controller.openLiveIslandSettings,
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('系统通知设置'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('完成'),
            ),
          ],
        );
      },
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.ok,
  });

  final String label;
  final String value;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 16,
            color: ok ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
