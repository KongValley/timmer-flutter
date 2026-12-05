import 'package:flutter/material.dart';

import '../controllers/timer_controller.dart';
import '../models/timer_record.dart';
import '../utils/app_snack_bar.dart';
import '../utils/duration_formatter.dart';
import 'motion_widgets.dart';

class RecordsPane extends StatefulWidget {
  const RecordsPane({
    super.key,
    required this.controller,
    this.onRecordApplied,
  });

  final TimerController controller;
  final VoidCallback? onRecordApplied;

  @override
  State<RecordsPane> createState() => _RecordsPaneState();
}

class _RecordsPaneState extends State<RecordsPane> {
  final TextEditingController _searchController = TextEditingController();
  RecordDateFilter _dateFilter = RecordDateFilter.all;
  RecordStatusFilter _statusFilter = RecordStatusFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部记录'),
        content: const Text('确定要清空所有历史计时记录吗？此操作无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await widget.controller.clearRecords();
    }
  }

  Future<void> _editRecordNote(TimerRecord record) async {
    final updatedNote = await showDialog<String>(
      context: context,
      builder: (context) => _EditNoteDialog(
        title: record.title,
        initialNote: record.note,
      ),
    );

    if (updatedNote != null) {
      await widget.controller.updateRecordNote(record.id, updatedNote);
    }
  }

  Future<void> _deleteWithUndo(TimerRecord record) async {
    await widget.controller.deleteRecord(record.id);
    if (!mounted) return;
    AppSnackBar.show(
      context,
      SnackBar(
        content: Text('已删除记录“${record.title}”'),
        action: SnackBarAction(
          label: '撤销',
          onPressed: () => widget.controller.restoreRecord(record),
        ),
      ),
    );
  }

  Future<void> _applyRecord(TimerRecord record) async {
    if (widget.controller.isRunning || widget.controller.isPaused) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('重置当前计时？'),
          content: Text(
            '当前正在计时，是否放弃本次进度并加载“${record.title}”的时长？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('继续当前'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('替换计时'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await widget.controller.applyRecordToTimer(record);
    widget.onRecordApplied?.call();
    if (!mounted) return;
    AppSnackBar.show(
      context,
      SnackBar(
        content: Text(
          '已加载“${record.title}” (${DurationFormatter.formatHumanDuration(record.plannedDurationSeconds)})',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SelectedListenableBuilder<int>(
      listenable: widget.controller,
      selector: () => widget.controller.structureVersion,
      builder: (context, _, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final stats = widget.controller.computeStats();
    final filtered = widget.controller.filteredRecords(
      dateFilter: _dateFilter,
      statusFilter: _statusFilter,
      query: _query,
    );

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Text(
                      '计时记录',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (stats.totalCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${stats.totalCount} 条',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const Spacer(),
                    if (stats.totalCount > 0)
                      TextButton.icon(
                        onPressed: _confirmClearAll,
                        icon: Icon(
                          Icons.delete_sweep_outlined,
                          size: 18,
                          color: colorScheme.error,
                        ),
                        label: Text(
                          '清空',
                          style: TextStyle(color: colorScheme.error),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),

                // Summary Stats Row
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: '今日专注',
                        value: stats.todayCount == 0
                            ? '0 分钟'
                            : DurationFormatter.formatHumanDuration(
                                stats.todaySeconds,
                              ),
                        subtitle: '${stats.todayCount} 次计时',
                        icon: Icons.today_rounded,
                        accent: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: '累计时长',
                        value: stats.totalSeconds == 0
                            ? '0 分钟'
                            : DurationFormatter.formatHumanDuration(
                                stats.totalSeconds,
                              ),
                        subtitle: '${stats.totalCount} 条记录',
                        icon: Icons.history_rounded,
                        accent: colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatCard(
                        label: '完成率',
                        value: '${stats.completionRatePercent}%',
                        subtitle: '${stats.completedCount}/${stats.totalCount} 完成',
                        icon: Icons.verified_outlined,
                        accent: theme.brightness == Brightness.dark
                            ? const Color(0xFF38BDF8)
                            : const Color(0xFF0891B2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Search + Filters
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '搜索计时名称或备注...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...RecordDateFilter.values.map(
                        (filter) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(filter.label),
                            selected: _dateFilter == filter,
                            onSelected: (_) =>
                                setState(() => _dateFilter = filter),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ...RecordStatusFilter.values
                          .where((f) => f != RecordStatusFilter.all)
                          .map(
                            (filter) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                label: Text(filter.label),
                                selected: _statusFilter == filter,
                                onSelected: (selected) {
                                  setState(() {
                                    _statusFilter = selected
                                        ? filter
                                        : RecordStatusFilter.all;
                                  });
                                },
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _EmptyRecordsView(hasAnyRecords: stats.totalCount > 0),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final record = filtered[index];
                final card = _RecordCard(
                  key: ValueKey(record.id),
                  record: record,
                  onReplay: () => _applyRecord(record),
                  onEditNote: () => _editRecordNote(record),
                  onDelete: () => _deleteWithUndo(record),
                );
                if (index >= 6) return card;
                return AnimatedEntrance(
                  key: ValueKey('anim_${record.id}'),
                  delay: Duration(milliseconds: 30 * index),
                  duration: const Duration(milliseconds: 240),
                  offset: const Offset(0, 0.03),
                  child: card,
                );
              },
            ),
          ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Align(
                key: ValueKey(value),
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    super.key,
    required this.record,
    required this.onReplay,
    required this.onEditNote,
    required this.onDelete,
  });

  final TimerRecord record;
  final VoidCallback onReplay;
  final VoidCallback onEditNote;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isCompleted = record.status == TimerRecordStatus.completed;
    final statusColor = isCompleted
        ? colorScheme.primary
        : colorScheme.tertiary;

    final durationText = isCompleted
        ? DurationFormatter.formatHumanDuration(record.actualDurationSeconds)
        : '实际 ${DurationFormatter.formatHumanDuration(record.actualDurationSeconds)} / 目标 ${DurationFormatter.formatHumanDuration(record.plannedDurationSeconds)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 2),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isCompleted
                    ? Icons.check_circle_outline_rounded
                    : Icons.timelapse_rounded,
                size: 20,
                color: statusColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          record.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          record.status.displayName,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    durationText,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DurationFormatter.formatDateTimeRange(
                      record.startedAt,
                      record.endedAt,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: record.note.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                record.note,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: onReplay,
                      tooltip: '再计一次',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.replay_rounded, size: 19),
                    ),
                    IconButton(
                      onPressed: onEditNote,
                      tooltip: '编辑备注',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_note_rounded, size: 20),
                    ),
                    IconButton(
                      onPressed: onDelete,
                      tooltip: '删除记录',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRecordsView extends StatelessWidget {
  const _EmptyRecordsView({required this.hasAnyRecords});

  final bool hasAnyRecords;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasAnyRecords
                  ? Icons.filter_list_off_rounded
                  : Icons.event_note_outlined,
              size: 52,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 12),
            Text(
              hasAnyRecords ? '没有符合筛选条件的记录' : '暂无计时记录',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyRecords
                  ? '试试清空搜索关键词或切换筛选标签'
                  : '完成倒计时或点击“完成打卡”后，记录会自动保存在这里',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditNoteDialog extends StatefulWidget {
  const _EditNoteDialog({
    required this.title,
    required this.initialNote,
  });

  final String title;
  final String initialNote;

  @override
  State<_EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<_EditNoteDialog> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('备注 · ${widget.title}'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SingleChildScrollView(
          child: TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: '记录备注',
              hintText: '补充任务收获或详情...',
            ),
            maxLength: 100,
            maxLines: 3,
            autofocus: true,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_noteController.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}
