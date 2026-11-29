import 'package:flutter_test/flutter_test.dart';
import 'package:taskspace/data/local_database.dart';

void main() {
  late LocalDatabase db;

  setUp(() async {
    db = await LocalDatabase.openInMemory();
  });

  tearDown(() async {
    await db.close();
  });

  test('initializes with a default local workspace and owner member', () async {
    final workspaces = await db.loadWorkspaces();
    expect(workspaces, hasLength(1));
    expect(workspaces.first.name, 'Personal Workspace');
    expect(workspaces.first.kind, 'local');

    final members = await db.loadMembers(workspaces.first.id);
    expect(members, hasLength(1));
    expect(members.first.displayName, 'You');
    expect(members.first.role, 'owner');
  });

  test('creates, renames, and soft-deletes workspaces while keeping at least one', () async {
    final initial = (await db.loadWorkspaces()).single;
    expect(
      () => db.deleteWorkspace(initial.id),
      throwsA(isA<StateError>()),
    );

    final thesis = await db.createWorkspace('Thesis Group A');
    expect(thesis.name, 'Thesis Group A');
    expect(await db.loadWorkspaces(), hasLength(2));

    await db.renameWorkspace(thesis.id, 'Thesis Group B');
    final renamed = (await db.loadWorkspaces()).firstWhere(
      (w) => w.id == thesis.id,
    );
    expect(renamed.name, 'Thesis Group B');

    await db.deleteWorkspace(thesis.id);
    final remaining = await db.loadWorkspaces();
    expect(remaining, hasLength(1));
    expect(remaining.single.id, initial.id);
  });

  test('manages online workspace members by UUID and blocks local member addition', () async {
    final localWorkspace = (await db.loadWorkspaces()).single;
    final owner = (await db.loadMembers(localWorkspace.id)).single;

    expect(
      () => db.removeMember(workspaceId: localWorkspace.id, userId: owner.userId),
      throwsA(isA<StateError>()),
    );

    const teammateUuid = '550e8400-e29b-41d4-a716-446655440000';
    expect(
      () => db.addMemberByUuid(
        workspaceId: localWorkspace.id,
        userId: teammateUuid,
        displayName: 'Alex Kim',
      ),
      throwsA(isA<StateError>()),
    );

    final onlineWorkspace = await db.createWorkspace(
      'Online Capstone',
      kind: 'shared',
    );
    expect(onlineWorkspace.isOnline, isTrue);

    expect(
      () => db.addMemberByUuid(
        workspaceId: onlineWorkspace.id,
        userId: 'not-a-uuid',
        displayName: 'Invalid',
      ),
      throwsA(isA<ArgumentError>()),
    );

    final teammate = await db.addMemberByUuid(
      workspaceId: onlineWorkspace.id,
      userId: teammateUuid.toUpperCase(),
      displayName: 'Alex Kim',
      role: 'member',
    );
    expect(teammate.userId, teammateUuid);
    expect(teammate.role, 'member');

    expect(
      () => db.addMemberByUuid(
        workspaceId: onlineWorkspace.id,
        userId: teammateUuid,
      ),
      throwsA(isA<StateError>()),
    );

    await db.updateMemberRole(
      workspaceId: onlineWorkspace.id,
      userId: teammate.userId,
      role: 'administrator',
    );
    final updated = (await db.loadMembers(onlineWorkspace.id)).firstWhere(
      (m) => m.userId == teammate.userId,
    );
    expect(updated.role, 'administrator');

    await db.removeMember(
      workspaceId: onlineWorkspace.id,
      userId: teammate.userId,
    );
    expect(await db.loadMembers(onlineWorkspace.id), hasLength(1));
  });

  test('tracks projects, progress counts, archiving, and detaching tasks on delete', () async {
    final workspace = (await db.loadWorkspaces()).single;
    final projectId = await db.createProject(
      workspaceId: workspace.id,
      name: 'Capstone Prototype',
      description: 'Core build for demo day',
      icon: 'rocket',
      priority: 'high',
    );

    final t1 = await db.createTask(
      workspaceId: workspace.id,
      projectId: projectId,
      title: 'Design schema',
      description: '',
      priority: 'normal',
      status: 'completed',
    );
    await db.createTask(
      workspaceId: workspace.id,
      projectId: projectId,
      title: 'Implement board view',
      description: '',
      priority: 'high',
      status: 'in_progress',
    );

    final loaded = await db.loadProjectById(workspace.id, projectId);
    expect(loaded, isNotNull);
    expect(loaded!.totalTasks, 2);
    expect(loaded.completedTasks, 1);
    expect(loaded.progress, closeTo(0.5, 0.001));

    await db.setProjectStatus(projectId, 'archived');
    expect(await db.loadProjects(workspace.id), isEmpty);
    expect(
      await db.loadProjects(workspace.id, includeArchived: true),
      hasLength(1),
    );

    await db.deleteProject(projectId);
    expect(await db.loadProjectById(workspace.id, projectId), isNull);

    final tasks = await db.loadTasks(
      workspaceId: workspace.id,
      assignedToMe: false,
    );
    expect(tasks, hasLength(2));
    expect(tasks.firstWhere((t) => t.id == t1).projectId, isNull);
  });

  test('supports task CRUD, assignees, status updates, duplication, and dashboard summary', () async {
    final workspace = await db.createWorkspace('Shared Team', kind: 'shared');
    final owner = (await db.loadMembers(workspace.id)).single;
    final teammate = await db.addMemberByUuid(
      workspaceId: workspace.id,
      userId: '6ba7b810-9dad-11d1-80b4-00c04fd430c8',
      displayName: 'Sam Rivera',
    );
    final projectId = await db.createProject(
      workspaceId: workspace.id,
      name: 'Literature Review',
    );

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final nextWeek = DateTime.now().add(const Duration(days: 7));

    final taskId = await db.createTask(
      workspaceId: workspace.id,
      projectId: projectId,
      title: 'Draft methodology section',
      description: 'Outline survey procedure',
      priority: 'urgent',
      status: 'todo',
      dueAt: yesterday,
      assigneeIds: [owner.userId, teammate.userId],
    );

    final copyId = await db.duplicateTask(taskId);
    expect(copyId, isNotNull);

    await db.updateTaskStatus(copyId!, 'completed');
    await db.createTask(
      workspaceId: workspace.id,
      projectId: projectId,
      title: 'Prepare slides',
      description: '',
      priority: 'normal',
      status: 'in_progress',
      dueAt: nextWeek,
      assigneeIds: [teammate.userId],
    );

    final allTasks = await db.loadTasks(
      workspaceId: workspace.id,
      assignedToMe: false,
    );
    expect(allTasks, hasLength(3));

    final myTasks = await db.loadTasks(
      workspaceId: workspace.id,
      assignedToMe: true,
    );
    expect(myTasks, hasLength(2));

    final original = allTasks.firstWhere((t) => t.id == taskId);
    expect(original.projectName, 'Literature Review');
    expect(original.assigneeNames, containsAll(['You', 'Sam Rivera']));

    final summary = await db.loadDashboardSummary(workspace.id);
    expect(summary.activeTasks, 2);
    expect(summary.completedTasks, 1);
    expect(summary.overdueTasks, 1);
    expect(summary.activeProjects, 1);
    expect(summary.upcomingTasks, hasLength(2));
    expect(summary.recentlyUpdatedTasks, hasLength(3));

    await db.deleteTask(taskId);
    final afterDelete = await db.loadDashboardSummary(workspace.id);
    expect(afterDelete.activeTasks, 1);
    expect(afterDelete.overdueTasks, 0);
  });

  test('clearLocalData resets database to a fresh personal workspace', () async {
    final workspace = (await db.loadWorkspaces()).single;
    await db.createWorkspace('Second Workspace');
    await db.createProject(workspaceId: workspace.id, name: 'Temp Project');
    await db.createTask(
      workspaceId: workspace.id,
      title: 'Temp Task',
      description: '',
      priority: 'low',
      status: 'backlog',
    );

    await db.clearLocalData();

    final workspaces = await db.loadWorkspaces();
    expect(workspaces, hasLength(1));
    expect(workspaces.first.name, 'Personal Workspace');
    expect(
      await db.loadTasks(workspaceId: workspaces.first.id, assignedToMe: false),
      isEmpty,
    );
  });

  test('manages subtasks without inflating top-level task lists', () async {
    final workspace = (await db.loadWorkspaces()).single;
    final parentId = await db.createTask(
      workspaceId: workspace.id,
      title: 'Write thesis chapter 2',
      description: '',
      priority: 'high',
      status: 'in_progress',
    );

    final sub1 = await db.createSubtask(
      parentTaskId: parentId,
      title: 'Gather references',
    );
    final sub2 = await db.createSubtask(
      parentTaskId: parentId,
      title: 'Draft methodology',
    );

    final topLevel = await db.loadTasks(
      workspaceId: workspace.id,
      assignedToMe: false,
    );
    expect(topLevel, hasLength(1));
    expect(topLevel.single.subtaskTotal, 2);
    expect(topLevel.single.subtaskCompleted, 0);

    await db.toggleSubtask(sub1);
    final updatedParent = await db.loadTaskById(parentId);
    expect(updatedParent!.subtaskCompleted, 1);
    expect(updatedParent.subtaskTotal, 2);

    await db.deleteSubtask(sub2);
    final remainingSubtasks = await db.loadSubtasks(parentId);
    expect(remainingSubtasks, hasLength(1));
    expect(remainingSubtasks.single.status, 'completed');

    await db.deleteTask(parentId);
    expect(await db.loadSubtasks(parentId), isEmpty);
  });

  test('persists tags, comments, activity history, and saved views', () async {
    final workspace = (await db.loadWorkspaces()).single;
    final tag = await db.createTag(
      workspaceId: workspace.id,
      name: 'chapter-1',
    );
    final deduped = await db.createTag(
      workspaceId: workspace.id,
      name: 'CHAPTER-1',
    );
    expect(deduped.id, tag.id);

    final taskId = await db.createTask(
      workspaceId: workspace.id,
      title: 'Review survey results',
      description: 'Check response distribution',
      priority: 'normal',
      status: 'todo',
      tagIds: [tag.id],
    );

    final newDue = DateTime(2026, 12, 15);
    await db.updateTaskDueDate(taskId, newDue);
    await db.updateTaskPriority(taskId, 'urgent');
    await db.updateTaskStatus(taskId, 'in_review');

    final comment = await db.addTaskComment(
      taskId: taskId,
      body: 'Ready for advisor feedback.',
    );
    expect(comment.authorName, 'You');

    final hydrated = await db.loadTaskById(taskId);
    expect(hydrated!.tags.map((t) => t.name), ['chapter-1']);
    expect(hydrated.commentCount, 1);
    expect(hydrated.priority, 'urgent');
    expect(hydrated.dueAt?.day, 15);

    final comments = await db.loadTaskComments(taskId);
    expect(comments, hasLength(1));
    await db.deleteTaskComment(comment.id);
    expect(await db.loadTaskComments(taskId), isEmpty);

    final activity = await db.loadTaskActivity(taskId);
    final actions = activity.map((a) => a.action).toList();
    expect(
      actions,
      containsAll(['created', 'due_date_changed', 'status_changed', 'comment_added']),
    );

    final view = await db.createSavedView(
      workspaceId: workspace.id,
      name: 'Urgent review',
      viewMode: 'board',
      filters: {'priority': 'urgent', 'tag': tag.id},
      sortBy: 'due_asc',
    );
    final views = await db.loadSavedViews(workspace.id);
    expect(views, hasLength(1));
    expect(views.single.name, 'Urgent review');
    expect(views.single.filters['priority'], 'urgent');

    await db.deleteSavedView(view.id);
    expect(await db.loadSavedViews(workspace.id), isEmpty);
  });
}
