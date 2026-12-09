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
    'MON',
    'TUE',
    'WED',
    'THU',
    'FRI',
    'SAT',
    'SUN',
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
    final days = _visibleDays();
    final today = _stripTime(DateTime.now());

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: TaskspaceTheme.maxContainerWidth,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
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
                          const EyebrowText('SCHEDULE'),
                          const SizedBox(height: 6),
                          Text(
                            'Calendar',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Track deadlines, double-click any date to add a task, or drag to reschedule.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            _createTaskOnDate(context, _selectedDate),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('New task'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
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
                        icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      ),
                      IconButton(
                        tooltip: _span == CalendarSpan.month
                            ? 'Next month'
                            : 'Next week',
                        onPressed: () => _stepPeriod(1),
                        icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      ),
                      Text(
                        _periodLabel(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                                  SizedBox(width: 320, child: agenda),
                                ],
                              );
                            }

                            return Column(
                              children: [
                                Expanded(flex: 6, child: calendarGrid),
                                const SizedBox(height: 14),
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
    await showTaskEditorSheet(
      context,
      initialDueAt: date,
      onSaved: () => invalidateWorkspaceData(ref),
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
    final p = context.palette;
    final rowCount = span == CalendarSpan.week ? 1 : (days.length ~/ 7);

    return FlatCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: p.subtleSurface,
              border: Border(bottom: BorderSide(color: p.border)),
            ),
            child: Row(
              children: [
                for (final label in weekdayLabels)
                  Expanded(
                    child: Center(child: EyebrowText(label)),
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
    final p = context.palette;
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
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isDragOver
                  ? p.tint(p.accent)
                  : isSelected
                  ? p.subtleSurface.withValues(alpha: 0.75)
                  : !isCurrentMonth
                  ? p.background
                  : p.surface,
              border: Border.all(
                color: isDragOver || isSelected ? p.textPrimary : p.border,
                width: isDragOver || isSelected ? 1 : 0.5,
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
                              color: p.accent,
                              borderRadius: BorderRadius.circular(
                                TaskspaceTheme.badgeRadius,
                              ),
                            )
                          : null,
                      child: Text(
                        '${date.day}',
                        style: TaskspaceTheme.monoStyle(
                          context,
                          fontSize: 11.5,
                          fontWeight: isToday || isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isToday
                              ? p.accentForeground
                              : isCurrentMonth
                              ? p.textPrimary
                              : p.textMuted.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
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
                                elevation: 2,
                                borderRadius: BorderRadius.circular(
                                  TaskspaceTheme.badgeRadius,
                                ),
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
                            style: TaskspaceTheme.monoStyle(
                              context,
                              fontSize: 10,
                              color: p.textMuted,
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
    final tone = task.isOverdue
        ? p.errorTone
        : completed
        ? p.successTone
        : p.neutralTone;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: tone.background,
          borderRadius: BorderRadius.circular(TaskspaceTheme.badgeRadius),
          border: Border.all(color: tone.border, width: 1),
        ),
        child: Text(
          task.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: tone.foreground,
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
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
            child: Row(
              children: [
                const FlatIconBadge(
                  icon: Icons.calendar_today_outlined,
                  compact: true,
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
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(34, 34),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: onCreateTask,
                  child: const Icon(Icons.add_rounded, size: 17),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          Expanded(
            child: tasks.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No tasks due on this day.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: onCreateTask,
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Schedule a task'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: p.border),
                    itemBuilder: (context, index) {
                      final task = tasks[index];
                      return InkWell(
                        onTap: () => onOpenTask(task),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                onPressed: () => onToggleComplete(task),
                                icon: Icon(
                                  task.status == 'completed'
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 19,
                                  color: task.status == 'completed'
                                      ? p.positive
                                      : p.textMuted,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                            decoration:
                                                task.status == 'completed'
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        FlatPill(
                                          label: taskStatusLabel(task.status),
                                          tone: taskStatusTone(p, task.status),
                                        ),
                                        FlatPill(
                                          label: priorityLabel(task.priority),
                                          tone: priorityTone(p, task.priority),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Change deadline',
                                onPressed: () => onPickNewDeadline(task),
                                icon: Icon(
                                  Icons.event_repeat_outlined,
                                  size: 17,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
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
