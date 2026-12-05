import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controllers/timer_controller.dart';
import '../services/display_refresh_service.dart';
import '../utils/app_snack_bar.dart';
import '../widgets/motion_widgets.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

class AboutScreen extends StatelessWidget {
  const AboutScreen({
    super.key,
    this.onOpenUrl,
    this.controller,
  });

  /// Optional override for launching external links (useful in tests).
  final ExternalUrlLauncher? onOpenUrl;

  /// Optional controller for exposing in-app Android refresh-rate controls.
  final TimerController? controller;

  static const String appName = '运动打卡 · Timmer Flutter';
  static const String appVersion = 'v1.4.1';
  static const String appLogoAsset = 'assets/images/app_poster_logo.png';
  static const String githubName = '大鹏';
  static const String githubUsername = 'KongValley';
  static const String githubAvatarAsset = 'assets/images/github_avatar.jpg';
  static const String githubBio = "console.log('Hello World!');";
  static const String githubLocation = 'Ningbo, Zhejiang, China';
  static const int githubPublicRepos = 64;
  static const String githubProfileUrl = 'https://github.com/KongValley';
  static const String repoUrl = 'https://github.com/KongValley/timmer-flutter';

  Future<void> _openExternalUrl(
    BuildContext context, {
    required String url,
    required String label,
  }) async {
    final uri = Uri.parse(url);
    var launched = false;
    try {
      if (onOpenUrl != null) {
        launched = await onOpenUrl!(uri);
      } else {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      launched = false;
    }

    if (launched || !context.mounted) return;

    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    AppSnackBar.show(
      context,
      SnackBar(
        content: Text('无法直接打开$label，已复制链接：$url'),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _copyLink(
    BuildContext context, {
    required String url,
    required String label,
  }) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    AppSnackBar.show(
      context,
      SnackBar(
        content: Text('已复制$label：$url'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  KeyEventResult _handleKeyEvent(BuildContext context, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }

    final snackBarController = AppSnackBarScope.read(context);
    if (snackBarController?.hasActive ?? false) {
      Tooltip.dismissAllToolTips();
      snackBarController!.dismissCurrent();
      return KeyEventResult.handled;
    }

    if (Tooltip.dismissAllToolTips()) {
      return KeyEventResult.handled;
    }

    Navigator.of(context).maybePop();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final snackBarController = AppSnackBarScope.maybeOf(context);
    final hasActiveSnackBar = snackBarController?.hasActive ?? false;

    return PopScope(
      canPop: !hasActiveSnackBar,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          snackBarController?.dismissCurrent();
        }
      },
      child: FocusScope(
        autofocus: true,
        onKeyEvent: (_, event) => _handleKeyEvent(context, event),
        child: Scaffold(
          appBar: AppBar(
            title: const Text(
              '关于',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Primary personal GitHub profile card
                    AnimatedEntrance(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              BouncyPress(
                                pressedScale: 0.94,
                                child: GestureDetector(
                                  onTap: () => _openExternalUrl(
                                    context,
                                    url: githubProfileUrl,
                                    label: 'GitHub 主页',
                                  ),
                                  child: Container(
                                    width: 82,
                                    height: 82,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          colorScheme.primary,
                                          colorScheme.secondary,
                                        ],
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: colorScheme.surface,
                                        shape: BoxShape.circle,
                                      ),
                                      child: ClipOval(
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Container(
                                              color:
                                                  colorScheme.primaryContainer,
                                              alignment: Alignment.center,
                                              child: Icon(
                                                Icons.person_rounded,
                                                size: 32,
                                                color: colorScheme
                                                    .onPrimaryContainer,
                                              ),
                                            ),
                                            Image.asset(
                                              githubAvatarAsset,
                                              key: const Key(
                                                'img_github_avatar',
                                              ),
                                              fit: BoxFit.cover,
                                              gaplessPlayback: true,
                                              frameBuilder: (
                                                context,
                                                child,
                                                frame,
                                                wasSynchronouslyLoaded,
                                              ) {
                                                if (wasSynchronouslyLoaded) {
                                                  return child;
                                                }
                                                return AnimatedOpacity(
                                                  opacity:
                                                      frame == null ? 0.0 : 1.0,
                                                  duration: const Duration(
                                                    milliseconds: 220,
                                                  ),
                                                  curve: Curves.easeOutCubic,
                                                  child: child,
                                                );
                                              },
                                              errorBuilder: (_, _, _) =>
                                                  const SizedBox.shrink(),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  githubName,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '@$githubUsername',
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colorScheme.outlineVariant.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                              ),
                              child: Text(
                                githubBio,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: const [
                                    'Consolas',
                                    'Courier New',
                                  ],
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.center,
                              children: [
                                _ProfileMetaChip(
                                  icon: Icons.location_on_outlined,
                                  label: githubLocation,
                                ),
                                _ProfileMetaChip(
                                  icon: Icons.folder_copy_outlined,
                                  label: '$githubPublicRepos 个公开仓库',
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    key: const Key('btn_open_github_profile'),
                                    onPressed: () => _openExternalUrl(
                                      context,
                                      url: githubProfileUrl,
                                      label: 'GitHub 主页',
                                    ),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 12,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 18,
                                    ),
                                    label: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text('访问 GitHub 主页'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  key: const Key('btn_copy_github_profile'),
                                  onPressed: () => _copyLink(
                                    context,
                                    url: githubProfileUrl,
                                    label: 'GitHub 链接',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 17,
                                  ),
                                  label: const Text('复制'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                    const SizedBox(height: 14),

                    // Links card
                    AnimatedEntrance(
                      delay: const Duration(milliseconds: 60),
                      child: Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GitHub 相关链接',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _LinkItemTile(
                              icon: Icons.person_outline_rounded,
                              title: '个人 GitHub 主页',
                              subtitle: githubProfileUrl,
                              onOpen: () => _openExternalUrl(
                                context,
                                url: githubProfileUrl,
                                label: 'GitHub 主页',
                              ),
                              onCopy: () => _copyLink(
                                context,
                                url: githubProfileUrl,
                                label: 'GitHub 链接',
                              ),
                            ),
                            const Divider(height: 10),
                            _LinkItemTile(
                              icon: Icons.source_outlined,
                              title: '本项目仓库 · timmer-flutter',
                              subtitle: repoUrl,
                              onOpen: () => _openExternalUrl(
                                context,
                                url: repoUrl,
                                label: '项目仓库',
                              ),
                              onCopy: () => _copyLink(
                                context,
                                url: repoUrl,
                                label: '仓库链接',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                    const SizedBox(height: 14),

                    if (controller != null &&
                        !kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android) ...[
                      AnimatedEntrance(
                        delay: const Duration(milliseconds: 100),
                        child: _DisplayRefreshSettingsCard(
                          controller: controller!,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // App info card
                    AnimatedEntrance(
                      delay: const Duration(milliseconds: 140),
                      child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.asset(
                                    appLogoAsset,
                                    key: const Key('img_app_poster_logo'),
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        appName,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '当前版本 $appVersion',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color:
                                                  colorScheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.secondaryContainer,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    appVersion,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onSecondaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '基于 Flutter 开发的跨平台运动倒计时与打卡激励工具，支持 Windows 桌面端与 Android 移动端本地持久化记录。',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _TechBadge(label: 'Flutter'),
                                _TechBadge(label: 'Material 3'),
                                _TechBadge(label: '120Hz+ 高刷'),
                                _TechBadge(label: 'Windows'),
                                _TechBadge(label: 'Android'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileMetaChip extends StatelessWidget {
  const _ProfileMetaChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colorScheme.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkItemTile extends StatelessWidget {
  const _LinkItemTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onOpen,
    required this.onCopy,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onOpen;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return BouncyPress(
      pressedScale: 0.985,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: '复制$title',
                visualDensity: VisualDensity.compact,
                onPressed: onCopy,
                icon: Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Icon(
                Icons.open_in_new_rounded,
                size: 17,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisplayRefreshSettingsCard extends StatefulWidget {
  const _DisplayRefreshSettingsCard({required this.controller});

  final TimerController controller;

  @override
  State<_DisplayRefreshSettingsCard> createState() =>
      _DisplayRefreshSettingsCardState();
}

class _DisplayRefreshSettingsCardState
    extends State<_DisplayRefreshSettingsCard> {
  @override
  void initState() {
    super.initState();
    widget.controller.refreshDisplayInfo();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SelectedListenableBuilder<int>(
      listenable: widget.controller,
      selector: () => widget.controller.structureVersion,
      builder: (context, _, _) {
        final mode = widget.controller.displayRefreshMode;
        final info = widget.controller.displayRefreshInfo;
        final maxHz = info.maxSupportedRefreshRate.round();
        final actualHz = info.currentRefreshRate.round();
        final targetHz = info.targetRefreshRate.round();
        final supportedText = info.supportedRefreshRates
            .map((r) => '${r.round()}Hz')
            .join(' / ');
        final isCappedBySystem =
            actualHz > 0 && targetHz >= 119 && actualHz < targetHz - 5;

        return Card(
          key: const Key('card_display_refresh_settings'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.speed_rounded,
                      size: 20,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '屏幕刷新率（应用内设置）',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (maxHz > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: info.supportsHighRefresh
                              ? colorScheme.primaryContainer
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '面板最高 ${maxHz}Hz',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: info.supportsHighRefresh
                                ? colorScheme.onPrimaryContainer
                                : colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SegmentedButton<DisplayRefreshMode>(
                    key: const Key('seg_refresh_mode'),
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    segments: const [
                      ButtonSegment<DisplayRefreshMode>(
                        value: DisplayRefreshMode.highest,
                        label: Text(
                          '120Hz+ 高刷',
                          key: Key('btn_refresh_highest'),
                        ),
                      ),
                      ButtonSegment<DisplayRefreshMode>(
                        value: DisplayRefreshMode.adaptive,
                        label: Text(
                          '智能自适应',
                          key: Key('btn_refresh_adaptive'),
                        ),
                      ),
                      ButtonSegment<DisplayRefreshMode>(
                        value: DisplayRefreshMode.standard,
                        label: Text(
                          '60Hz 节能',
                          key: Key('btn_refresh_standard'),
                        ),
                      ),
                    ],
                    selected: {mode},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      widget.controller.setDisplayRefreshMode(selection.first);
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  mode.description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (supportedText.isNotEmpty || targetHz > 0 || actualHz > 0)
                        Text(
                          [
                            if (supportedText.isNotEmpty) '支持：$supportedText',
                            if (targetHz > 0) '当前申请：${targetHz}Hz',
                            if (actualHz > 0) '屏幕实际：${actualHz}Hz',
                          ].join(' · '),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isCappedBySystem
                                ? colorScheme.tertiary
                                : colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (supportedText.isNotEmpty || targetHz > 0 || actualHz > 0)
                        const SizedBox(height: 4),
                      Text(
                        isCappedBySystem
                            ? '当前已向系统与 SurfaceFlinger 申请 ${targetHz}Hz，但检测到系统电源/场景调度当前限制实际输出为 ${actualHz}Hz；若高刷列表中显示「跟随应用内设置」且游戏加速/云控锁帧，需在系统侧解除限制后方可解锁原生 ${targetHz}Hz。'
                            : '若澎湃OS 高刷列表显示「跟随应用内设置」，应用将按上述挡位向系统与 SurfaceFlinger 请求高刷新率；系统温控/静态省电时仍可能由系统调度降频。',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const Key('btn_open_display_settings'),
                    onPressed: widget.controller.openDisplaySettings,
                    icon: const Icon(Icons.display_settings_outlined, size: 17),
                    label: const Text('系统显示设置'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TechBadge extends StatelessWidget {
  const _TechBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
