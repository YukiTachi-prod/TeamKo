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
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.dueAt,
    required this.createdAt,
    required this.updatedAt,
    required this.assigneeIds,
    required this.assigneeNames,
  });

  final String id;
  final String workspaceId;
  final String? projectId;
  final String? projectName;
  final String title;
  final String description;
  final String status;
  final String priority;
  final DateTime? dueAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<String> assigneeIds;
  final List<String> assigneeNames;

  bool get isOverdue =>
      status != 'completed' &&
      dueAt != null &&
      dueAt!.isBefore(DateTime.now());

  factory TaskRecord.fromMap(
    Map<String, Object?> row, {
    List<String> assigneeIds = const [],
    List<String> assigneeNames = const [],
  }) => TaskRecord(
    id: row['id']! as String,
    workspaceId: row['workspace_id']! as String,
    projectId: row['project_id'] as String?,
    projectName: row['project_name'] as String?,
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
