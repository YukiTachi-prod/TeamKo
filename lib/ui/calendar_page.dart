import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_database.dart';
import 'flat_components.dart';
import 'task_detail_panel.dart';
import 'task_editor_dialog.dart';
import 'theme.dart';

enum CalendarSpan { month, week }

class CalendarPage extends ConsumerStatefulWidget {
  const CalendarPage({super.key});

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  CalendarSpan _span = CalendarSpan.month;
  late DateTime _focusedDate = _stripTime(DateTime.now());
  late DateTime _selectedDate = _stripTime(DateTime.now());

  static DateTime _stripTime(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _weekdayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  void _stepPeriod(int delta) {
    setState(() {
      if (_span == CalendarSpan.month) {
        _focusedDate = DateTime(
          _focusedDate.year,
          _focusedDate.month + delta,
          1,
        );
      } else {
        _focusedDate = _focusedDate.add(Duration(days: delta * 7));
        _selectedDate = _selectedDate.add(Duration(days: delta * 7));
      }
    });
  }

  void _goToToday() {
    final today = _stripTime(DateTime.now());
    setState(() {
      _focusedDate = today;
      _selectedDate = today;
    });
  }

  List<DateTime> _visibleDays() {
    if (_span == CalendarSpan.week) {
      final monday = _focusedDate.subtract(
        Duration(days: _focusedDate.weekday - DateTime.monday),
      );
      return List.generate(
        7,
        (i) => DateTime(monday.year, monday.month, monday.day + i),
      );
    }

    final firstOfMonth = DateTime(_focusedDate.year, _focusedDate.month, 1);
    final leadingDays = firstOfMonth.weekday - DateTime.monday;
    final gridStart = firstOfMonth.subtract(Duration(days: leadingDays));
    final lastOfMonth = DateTime(_focusedDate.year, _focusedDate.month + 1, 0);
    final totalNeeded = leadingDays + lastOfMonth.day;
    final cellCount = totalNeeded <= 35 ? 35 : 42;
    return List.generate(
      cellCount,
      (i) => DateTime(gridStart.year, gridStart.month, gridStart.day + i),
    );
  }

  String _periodLabel() {
    if (_span == CalendarSpan.month) {
      return '${_monthNames[_focusedDate.month - 1]} ${_focusedDate.year}';
    }
    final days = _visibleDays();
    final start = days.first;
    final end = days.last;
    if (start.month == end.month) {
      return '${_monthNames[start.month - 1]} ${start.day}–${end.day}, ${end.year}';
    }
    return '${_monthNames[start.month - 1].substring(0, 3)} ${start.day} – ${_monthNames[end.month - 1].substring(0, 3)} ${end.day}, ${end.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(
      taskQueryProvider(const TaskQuery(assignedToMe: false)),
    );
    final colors = Theme.of(context).colorScheme;
    final days = _visibleDays();
    final today = _stripTime(DateTime.now());

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Calendar',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Track deadlines, create tasks on any date, or drag tasks to reschedule.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            _createTaskOnDate(context, _selectedDate),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('New task'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<CalendarSpan>(
                        showSelectedIcon: false,
                        selected: {_span},
                        onSelectionChanged: (set) =>
                            setState(() => _span = set.first),
                        segments: const [
                          ButtonSegment(
                            value: CalendarSpan.month,
                            label: Text('Month'),
                          ),
                          ButtonSegment(
                            value: CalendarSpan.week,
                            label: Text('Week'),
                          ),
                        ],
                      ),
                      OutlinedButton(
                        onPressed: _goToToday,
                        child: const Text('Today'),
                      ),
                      IconButton(
                        tooltip: _span == CalendarSpan.month
                            ? 'Previous month'
                            : 'Previous week',
                        onPressed: () => _stepPeriod(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      IconButton(
                        tooltip: _span == CalendarSpan.month
                            ? 'Next month'
                            : 'Next week',
                        onPressed: () => _stepPeriod(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                      Text(
                        _periodLabel(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: tasksAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: TextButton(
                          onPressed: () => ref.invalidate(
                            taskQueryProvider(
                              const TaskQuery(assignedToMe: false),
                            ),
                          ),
                          child: const Text('Could not load calendar. Retry'),
                        ),
                      ),
                      data: (tasks) {
                        final tasksByDate = <DateTime, List<TaskRecord>>{};
                        for (final task in tasks) {
                          if (task.dueAt == null) continue;
                          final key = _stripTime(task.dueAt!);
                          tasksByDate.putIfAbsent(key, () => []).add(task);
                        }
                        final selectedDayTasks =
                            tasksByDate[_selectedDate] ?? const <TaskRecord>[];

                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 940;
                            final calendarGrid = _CalendarGrid(
                              span: _span,
                              days: days,
                              focusedMonth: _focusedDate.month,
                              today: today,
                              selectedDate: _selectedDate,
                              weekdayLabels: _weekdayLabels,
                              tasksByDate: tasksByDate,
                              onSelectDate: (date) => setState(() {
                                _selectedDate = date;
                                _focusedDate = date;
                              }),
                              onCreateOnDate: (date) =>
                                  _createTaskOnDate(context, date),
                              onOpenTask: (task) =>
                                  showTaskDetailPanel(context, task.id),
                              onRescheduleTask: _rescheduleTask,
                            );

                            final agenda = _SelectedDayAgenda(
                              date: _selectedDate,
                              tasks: selectedDayTasks,
                              onCreateTask: () =>
                                  _createTaskOnDate(context, _selectedDate),
                              onOpenTask: (task) =>
                                  showTaskDetailPanel(context, task.id),
                              onToggleComplete: _toggleComplete,
                              onPickNewDeadline: (task) =>
                                  _pickNewDeadline(context, task),
                            );

                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(flex: 7, child: calendarGrid),
                                  const SizedBox(width: 16),
                                  SizedBox(width: 310, child: agenda),
                                ],
                              );
                            }

                            return Column(
                              children: [
                                Expanded(flex: 6, child: calendarGrid),
                                const SizedBox(height: 12),
                                Expanded(flex: 4, child: agenda),
                              ],
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createTaskOnDate(BuildContext context, DateTime date) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TaskEditorDialog(
        initialDueAt: date,
        onSaved: () => invalidateWorkspaceData(ref),
      ),
    );
  }

  Future<void> _rescheduleTask(TaskRecord task, DateTime newDate) async {
    if (task.dueAt != null && _isSameDay(task.dueAt!, newDate)) return;
    await ref
        .read(localDatabaseProvider)
        .updateTaskDueDate(task.id, newDate);
    invalidateWorkspaceData(ref);
  }

  Future<void> _pickNewDeadline(BuildContext context, TaskRecord task) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: task.dueAt ?? _selectedDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null) return;
    await _rescheduleTask(task, picked);
  }

  Future<void> _toggleComplete(TaskRecord task) async {
    final role = await ref.read(currentWorkspaceRoleProvider.future);
    if (!canToggleTaskCompletion(role)) return;
    final next = task.status == 'completed' ? 'todo' : 'completed';
    await ref.read(localDatabaseProvider).updateTaskStatus(task.id, next);
    invalidateWorkspaceData(ref);
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.span,
    required this.days,
    required this.focusedMonth,
    required this.today,
    required this.selectedDate,
    required this.weekdayLabels,
    required this.tasksByDate,
    required this.onSelectDate,
    required this.onCreateOnDate,
    required this.onOpenTask,
    required this.onRescheduleTask,
  });

  final CalendarSpan span;
  final List<DateTime> days;
  final int focusedMonth;
  final DateTime today;
  final DateTime selectedDate;
  final List<String> weekdayLabels;
  final Map<DateTime, List<TaskRecord>> tasksByDate;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onCreateOnDate;
  final ValueChanged<TaskRecord> onOpenTask;
  final void Function(TaskRecord task, DateTime newDate) onRescheduleTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final rowCount = span == CalendarSpan.week ? 1 : (days.length ~/ 7);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Row(
              children: [
                for (final label in weekdayLabels)
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                for (var row = 0; row < rowCount; row++)
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var col = 0; col < 7; col++)
                          Expanded(
                            child: _DayCell(
                              date: days[row * 7 + col],
                              isCurrentMonth:
                                  span == CalendarSpan.week ||
                                  days[row * 7 + col].month == focusedMonth,
                              isToday: _CalendarPageState._isSameDay(
                                days[row * 7 + col],
                                today,
                              ),
                              isSelected: _CalendarPageState._isSameDay(
                                days[row * 7 + col],
                                selectedDate,
                              ),
                              showAllTasks: span == CalendarSpan.week,
                              tasks:
                                  tasksByDate[days[row * 7 + col]] ?? const [],
                              onTap: () => onSelectDate(days[row * 7 + col]),
                              onDoubleTap: () =>
                                  onCreateOnDate(days[row * 7 + col]),
                              onOpenTask: onOpenTask,
                              onDropTask: (task) => onRescheduleTask(
                                task,
                                days[row * 7 + col],
                              ),
                            ),
                          ),
                      ],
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

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isCurrentMonth,
    required this.isToday,
    required this.isSelected,
    required this.showAllTasks,
    required this.tasks,
    required this.onTap,
    required this.onDoubleTap,
    required this.onOpenTask,
    required this.onDropTask,
  });

  final DateTime date;
  final bool isCurrentMonth;
  final bool isToday;
  final bool isSelected;
  final bool showAllTasks;
  final List<TaskRecord> tasks;
  final VoidCallback onTap;
  final VoidCallback onDoubleTap;
  final ValueChanged<TaskRecord> onOpenTask;
  final ValueChanged<TaskRecord> onDropTask;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final maxVisible = showAllTasks ? tasks.length : 3;
    final visible = tasks.take(maxVisible).toList(growable: false);
    final overflow = tasks.length - visible.length;

    return DragTarget<TaskRecord>(
      onAcceptWithDetails: (details) => onDropTask(details.data),
      builder: (context, candidateData, _) {
        final isDragOver = candidateData.isNotEmpty;
        return InkWell(
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: isDragOver
                  ? colors.primary.withValues(alpha: 0.12)
                  : isSelected
                  ? colors.primary.withValues(alpha: 0.06)
                  : !isCurrentMonth
                  ? colors.surfaceContainerLow.withValues(alpha: 0.5)
                  : null,
              border: Border.all(
                color: isDragOver || isSelected
                    ? colors.primary.withValues(alpha: 0.65)
                    : Theme.of(context).dividerColor.withValues(alpha: 0.5),
                width: isDragOver || isSelected ? 1.2 : 0.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: isToday
                          ? BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(10),
                            )
                          : null,
                      child: Text(
                        '${date.day}',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: isToday || isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isToday
                              ? colors.onPrimary
                              : isCurrentMonth
                              ? colors.onSurface
                              : colors.onSurfaceVariant.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final task in visible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Draggable<TaskRecord>(
                              data: task,
                              feedback: Material(
                                elevation: 4,
                                borderRadius: BorderRadius.circular(6),
                                child: SizedBox(
                                  width: 150,
                                  child: _CalendarTaskChip(
                                    task: task,
                                    onTap: () {},
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: _CalendarTaskChip(
                                  task: task,
                                  onTap: () {},
                                ),
                              ),
                              child: _CalendarTaskChip(
                                task: task,
                                onTap: () => onOpenTask(task),
                              ),
                            ),
                          ),
                        if (overflow > 0)
                          Text(
                            '+$overflow more',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                          ),
                      ],
                    ),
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

class _CalendarTaskChip extends StatelessWidget {
  const _CalendarTaskChip({required this.task, required this.onTap});

  final TaskRecord task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final completed = task.status == 'completed';
    final semanticColor = task.isOverdue
        ? p.negative
        : completed
        ? p.positive
        : p.accent;
    final bgColor = p.tint(semanticColor);
    final fgColor = semanticColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          task.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: fgColor,
            decoration: completed ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

class _SelectedDayAgenda extends StatelessWidget {
  const _SelectedDayAgenda({
    required this.date,
    required this.tasks,
    required this.onCreateTask,
    required this.onOpenTask,
    required this.onToggleComplete,
    required this.onPickNewDeadline,
  });

  final DateTime date;
  final List<TaskRecord> tasks;
  final VoidCallback onCreateTask;
  final ValueChanged<TaskRecord> onOpenTask;
  final ValueChanged<TaskRecord> onToggleComplete;
  final ValueChanged<TaskRecord> onPickNewDeadline;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dateLabel = MaterialLocalizations.of(context).formatMediumDate(date);

    return FlatCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FlatIconBadge(
                icon: Icons.calendar_today_outlined,
                compact: true,
                color: p.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateLabel,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${tasks.length} ${tasks.length == 1 ? 'task' : 'tasks'} due',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Add task on $dateLabel',
                onPressed: onCreateTask,
                icon: const Icon(Icons.add_rounded, size: 19),
              ),
            ],
          ),
          const Divider(height: 20),
          Expanded(
            child: tasks.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'No tasks due on this day.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: onCreateTask,
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Schedule a task'),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return Container(
                        decoration: BoxDecoration(
                          color: p.subtleSurface,
                          borderRadius: BorderRadius.circular(
                            TaskspaceTheme.controlRadius,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.fromLTRB(
                            14,
                            4,
                            12,
                            4,
                          ),
                          horizontalTitleGap: 10,
                          onTap: () => onOpenTask(task),
                          leading: IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            onPressed: () => onToggleComplete(task),
                            icon: Icon(
                              task.status == 'completed'
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 20,
                              color: task.status == 'completed'
                                  ? p.positive
                                  : p.textSecondary,
                            ),
                          ),
                          title: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              decoration: task.status == 'completed'
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 6,
                              children: [
                                FlatPill(
                                  label: taskStatusLabel(task.status),
                                  color: taskStatusColor(p, task.status),
                                ),
                                FlatPill(
                                  label: priorityLabel(task.priority),
                                  color: priorityColor(p, task.priority),
                                ),
                              ],
                            ),
                          ),
                          trailing: IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Change deadline',
                            onPressed: () => onPickNewDeadline(task),
                            icon: Icon(
                              Icons.event_repeat_outlined,
                              size: 18,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
