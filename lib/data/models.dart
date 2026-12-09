import 'dart:convert';

class WorkspaceRecord {
  const WorkspaceRecord({
    required this.id,
    required this.name,
    required this.kind,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String kind;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOnline => kind == 'shared';
  bool get isLocal => kind != 'shared';

  factory WorkspaceRecord.fromMap(Map<String, Object?> row) => WorkspaceRecord(
    id: row['id']! as String,
    name: row['name']! as String,
    kind: row['kind']! as String,
    createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
  );
}

class MemberRecord {
  const MemberRecord({
    required this.userId,
    required this.workspaceId,
    required this.displayName,
    required this.role,
    required this.joinedAt,
  });

  final String userId;
  final String workspaceId;
  final String displayName;
  final String role;
  final DateTime joinedAt;

  factory MemberRecord.fromMap(Map<String, Object?> row) => MemberRecord(
    userId: row['user_id']! as String,
    workspaceId: row['workspace_id']! as String,
    displayName: row['display_name']! as String,
    role: row['role']! as String,
    joinedAt: DateTime.parse(row['joined_at']! as String).toLocal(),
  );
}

class TagRecord {
  const TagRecord({
    required this.id,
    required this.workspaceId,
    required this.name,
    this.color,
  });

  final String id;
  final String workspaceId;
  final String name;
  final String? color;

  factory TagRecord.fromMap(Map<String, Object?> row) => TagRecord(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    name: row['name']! as String,
    color: row['color'] as String?,
  );
}

class TaskCommentRecord {
  const TaskCommentRecord({
    required this.id,
    required this.taskId,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String taskId;
  final String authorId;
  final String authorName;
  final String body;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory TaskCommentRecord.fromMap(Map<String, Object?> row) =>
      TaskCommentRecord(
        id: row['id']! as String,
        taskId: row['task_id']! as String,
        authorId: row['author_id']! as String,
        authorName: (row['author_name'] as String?) ?? 'Member',
        body: row['body']! as String,
        createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
        updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
      );
}

class ActivityLogRecord {
  const ActivityLogRecord({
    required this.id,
    required this.workspaceId,
    required this.taskId,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.details,
    required this.createdAt,
  });

  final String id;
  final String workspaceId;
  final String? taskId;
  final String? actorId;
  final String actorName;
  final String action;
  final Map<String, Object?> details;
  final DateTime createdAt;

  factory ActivityLogRecord.fromMap(Map<String, Object?> row) {
    Map<String, Object?> parsed = const {};
    final raw = row['details_json'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        }
      } catch (_) {}
    }
    return ActivityLogRecord(
      id: row['id']! as String,
      workspaceId: row['workspace_id']! as String,
      taskId: row['task_id'] as String?,
      actorId: row['actor_id'] as String?,
      actorName: (row['actor_name'] as String?) ?? 'System',
      action: row['action']! as String,
      details: parsed,
      createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
    );
  }

  String describe() {
    switch (action) {
      case 'created':
        return '$actorName created this task';
      case 'duplicated':
        return '$actorName duplicated this task';
      case 'status_changed':
        final from = details['from'] as String?;
        final to = details['to'] as String?;
        if (from != null && to != null) {
          return '$actorName moved status from ${taskStatusLabel(from)} to ${taskStatusLabel(to)}';
        }
        return '$actorName updated task status';
      case 'due_date_changed':
        final to = details['to'] as String?;
        if (to == null || to.isEmpty) {
          return '$actorName cleared the due date';
        }
        return '$actorName changed the due date';
      case 'updated':
        final fields = (details['fields'] as List?)?.cast<String>() ?? const [];
        if (fields.isNotEmpty) {
          return '$actorName updated ${fields.join(', ')}';
        }
        return '$actorName edited this task';
      case 'subtask_added':
        final title = details['title'] as String?;
        return title != null
            ? '$actorName added subtask “$title”'
            : '$actorName added a subtask';
      case 'subtask_completed':
        final title = details['title'] as String?;
        return title != null
            ? '$actorName completed subtask “$title”'
            : '$actorName completed a subtask';
      case 'subtask_reopened':
        final title = details['title'] as String?;
        return title != null
            ? '$actorName reopened subtask “$title”'
            : '$actorName reopened a subtask';
      case 'subtask_deleted':
        final title = details['title'] as String?;
        return title != null
            ? '$actorName removed subtask “$title”'
            : '$actorName removed a subtask';
      case 'comment_added':
        return '$actorName commented';
      case 'tag_added':
        final tag = details['tag'] as String?;
        return tag != null
            ? '$actorName added tag #$tag'
            : '$actorName added a tag';
      case 'tag_removed':
        final tag = details['tag'] as String?;
        return tag != null
            ? '$actorName removed tag #$tag'
            : '$actorName removed a tag';
      default:
        return '$actorName performed $action';
    }
  }
}

class NotificationRecord {
  const NotificationRecord({
    required this.id,
    required this.workspaceId,
    required this.userId,
    this.taskId,
    required this.kind,
    required this.payload,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String workspaceId;
  final String userId;
  final String? taskId;
  final String kind;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  String get workspaceName =>
      (payload['workspace_name'] as String?)?.trim().isNotEmpty == true
      ? (payload['workspace_name']! as String).trim()
      : 'Online workspace';

  String get title => switch (kind) {
    'workspace_invite' => 'Added to $workspaceName',
    _ => 'Workspace notification',
  };

  String get message {
    if (kind == 'workspace_invite') {
      final inviter = (payload['invited_by'] as String?)?.trim();
      final role = (payload['role'] as String?)?.trim();
      final rolePart = role != null && role.isNotEmpty
          ? ' as ${memberRoleLabel(role)}'
          : '';
      if (inviter != null && inviter.isNotEmpty) {
        return '$inviter invited you to “$workspaceName”$rolePart.';
      }
      return 'You were invited to “$workspaceName”$rolePart.';
    }
    return (payload['message'] as String?) ?? 'You have a new notification.';
  }

  factory NotificationRecord.fromMap(Map<String, Object?> row) {
    Map<String, Object?> parsed = const {};
    final raw = row['payload_json'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        }
      } catch (_) {}
    } else if (raw is Map<String, dynamic>) {
      parsed = raw;
    }
    return NotificationRecord(
      id: row['id']! as String,
      workspaceId: row['workspace_id']! as String,
      userId: row['user_id']! as String,
      taskId: row['task_id'] as String?,
      kind: row['kind']! as String,
      payload: parsed,
      createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
      readAt: row['read_at'] == null
          ? null
          : DateTime.parse(row['read_at']! as String).toLocal(),
    );
  }
}

class SavedViewRecord {
  const SavedViewRecord({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.viewMode,
    required this.filters,
    required this.sortBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String workspaceId;
  final String name;
  final String viewMode;
  final Map<String, Object?> filters;
  final String sortBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory SavedViewRecord.fromMap(Map<String, Object?> row) {
    Map<String, Object?> parsed = const {};
    final raw = row['filter_json'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        }
      } catch (_) {}
    }
    return SavedViewRecord(
      id: row['id']! as String,
      workspaceId: row['workspace_id']! as String,
      name: row['name']! as String,
      viewMode: row['view_mode']! as String,
      filters: parsed,
      sortBy: row['sort_by']! as String,
      createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
      updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
    );
  }
}

class ProjectRecord {
  const ProjectRecord({
    required this.id,
    required this.workspaceId,
    required this.name,
    required this.description,
    required this.icon,
    required this.status,
    required this.priority,
    required this.startsAt,
    required this.dueAt,
    required this.updatedAt,
    required this.totalTasks,
    required this.completedTasks,
  });

  final String id;
  final String workspaceId;
  final String name;
  final String description;
  final String? icon;
  final String status;
  final String priority;
  final DateTime? startsAt;
  final DateTime? dueAt;
  final DateTime updatedAt;
  final int totalTasks;
  final int completedTasks;

  double get progress => totalTasks == 0 ? 0 : completedTasks / totalTasks;

  factory ProjectRecord.fromMap(Map<String, Object?> row) => ProjectRecord(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    name: row['name']! as String,
    description: (row['description'] as String?) ?? '',
    icon: row['icon'] as String?,
    status: row['status']! as String,
    priority: row['priority']! as String,
    startsAt: row['starts_at'] == null
        ? null
        : DateTime.parse(row['starts_at']! as String).toLocal(),
    dueAt: row['due_at'] == null
        ? null
        : DateTime.parse(row['due_at']! as String).toLocal(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
    totalTasks: (row['total_tasks'] as int?) ?? 0,
    completedTasks: (row['completed_tasks'] as int?) ?? 0,
  );
}

class TaskRecord {
  const TaskRecord({
    required this.id,
    required this.workspaceId,
    required this.projectId,
    required this.projectName,
    this.parentTaskId,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.dueAt,
    required this.createdAt,
    required this.updatedAt,
    required this.assigneeIds,
    required this.assigneeNames,
    this.tags = const [],
    this.subtaskTotal = 0,
    this.subtaskCompleted = 0,
    this.commentCount = 0,
  });

  final String id;
  final String workspaceId;
  final String? projectId;
  final String? projectName;
  final String? parentTaskId;
  final String title;
  final String description;
  final String status;
  final String priority;
  final DateTime? dueAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> assigneeIds;
  final List<String> assigneeNames;
  final List<TagRecord> tags;
  final int subtaskTotal;
  final int subtaskCompleted;
  final int commentCount;

  bool get isOverdue =>
      status != 'completed' &&
      dueAt != null &&
      dueAt!.isBefore(DateTime.now());

  bool get isDueToday {
    if (dueAt == null) return false;
    final now = DateTime.now();
    return dueAt!.year == now.year &&
        dueAt!.month == now.month &&
        dueAt!.day == now.day;
  }

  factory TaskRecord.fromMap(
    Map<String, Object?> row, {
    List<String> assigneeIds = const [],
    List<String> assigneeNames = const [],
    List<TagRecord> tags = const [],
    int subtaskTotal = 0,
    int subtaskCompleted = 0,
    int commentCount = 0,
  }) => TaskRecord(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    projectId: row['project_id'] as String?,
    projectName: row['project_name'] as String?,
    parentTaskId: row['parent_task_id'] as String?,
    title: row['title']! as String,
    description: row['description']! as String,
    status: row['status']! as String,
    priority: row['priority']! as String,
    dueAt: row['due_at'] == null
        ? null
        : DateTime.parse(row['due_at']! as String).toLocal(),
    createdAt: DateTime.parse(row['created_at']! as String).toLocal(),
    updatedAt: DateTime.parse(row['updated_at']! as String).toLocal(),
    assigneeIds: assigneeIds,
    assigneeNames: assigneeNames,
    tags: tags,
    subtaskTotal: subtaskTotal,
    subtaskCompleted: subtaskCompleted,
    commentCount: commentCount,
  );
}

class DashboardSummary {
  const DashboardSummary({
    required this.workspaceId,
    required this.workspaceName,
    required this.activeTasks,
    required this.completedTasks,
    required this.overdueTasks,
    required this.activeProjects,
    required this.upcomingTasks,
    required this.recentlyUpdatedTasks,
  });

  final String workspaceId;
  final String workspaceName;
  final int activeTasks;
  final int completedTasks;
  final int overdueTasks;
  final int activeProjects;
  final List<TaskRecord> upcomingTasks;
  final List<TaskRecord> recentlyUpdatedTasks;

  int get totalTasks => activeTasks + completedTasks;
  double get completionRate =>
      totalTasks == 0 ? 0 : completedTasks / totalTasks;
}

class TaskQuery {
  const TaskQuery({this.assignedToMe = false, this.projectId});

  final bool assignedToMe;
  final String? projectId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TaskQuery &&
          other.assignedToMe == assignedToMe &&
          other.projectId == projectId;

  @override
  int get hashCode => Object.hash(assignedToMe, projectId);
}

const kTaskStatuses = [
  'backlog',
  'todo',
  'in_progress',
  'in_review',
  'completed',
];

const kPriorities = ['low', 'normal', 'high', 'urgent'];

const kProjectStatuses = ['active', 'paused', 'completed', 'archived'];

const kMemberRoles = ['owner', 'administrator', 'member', 'viewer'];

const kTaskSortOptions = [
  'default',
  'due_asc',
  'due_desc',
  'priority_desc',
  'priority_asc',
  'updated_desc',
  'title_asc',
];

const kDeadlineFilters = ['overdue', 'today', 'upcoming', 'no_due_date'];

const kTagColorHexes = [
  '#0F4C81',
  '#065F46',
  '#B45309',
  '#9F1239',
  '#475569',
  '#0F766E',
  '#B91C1C',
  '#52525B',
];

String taskStatusLabel(String status) => switch (status) {
  'todo' => 'To Do',
  'in_progress' => 'In Progress',
  'in_review' => 'In Review',
  'completed' => 'Completed',
  _ => 'Backlog',
};

String priorityLabel(String priority) => switch (priority) {
  'low' => 'Low',
  'high' => 'High',
  'urgent' => 'Urgent',
  _ => 'Normal',
};

int priorityWeight(String priority) => switch (priority) {
  'urgent' => 3,
  'high' => 2,
  'normal' => 1,
  _ => 0,
};

String projectStatusLabel(String status) => switch (status) {
  'paused' => 'Paused',
  'completed' => 'Completed',
  'archived' => 'Archived',
  _ => 'Active',
};

String memberRoleLabel(String role) => switch (role) {
  'owner' => 'Owner',
  'administrator' => 'Administrator',
  'viewer' => 'Viewer',
  _ => 'Member',
};

String taskSortLabel(String sort) => switch (sort) {
  'due_asc' => 'Due date (earliest)',
  'due_desc' => 'Due date (latest)',
  'priority_desc' => 'Priority (highest)',
  'priority_asc' => 'Priority (lowest)',
  'updated_desc' => 'Recently updated',
  'title_asc' => 'Title (A–Z)',
  _ => 'Default order',
};

String deadlineFilterLabel(String filter) => switch (filter) {
  'overdue' => 'Overdue',
  'today' => 'Due today',
  'upcoming' => 'Next 7 days',
  'no_due_date' => 'No due date',
  _ => 'Any deadline',
};
