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

  test('manages local members and prevents removing the last owner', () async {
    final workspace = (await db.loadWorkspaces()).single;
    final owner = (await db.loadMembers(workspace.id)).single;

    expect(
      () => db.removeMember(workspaceId: workspace.id, userId: owner.userId),
      throwsA(isA<StateError>()),
    );

    final teammate = await db.addLocalMember(
      workspaceId: workspace.id,
      displayName: 'Alex Kim',
      role: 'member',
    );
    expect(teammate.role, 'member');

    await db.updateMemberRole(
      workspaceId: workspace.id,
      userId: teammate.userId,
      role: 'administrator',
    );
    final updated = (await db.loadMembers(workspace.id)).firstWhere(
      (m) => m.userId == teammate.userId,
    );
    expect(updated.role, 'administrator');

    await db.removeMember(workspaceId: workspace.id, userId: teammate.userId);
    expect(await db.loadMembers(workspace.id), hasLength(1));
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
    final workspace = (await db.loadWorkspaces()).single;
    final owner = (await db.loadMembers(workspace.id)).single;
    final teammate = await db.addLocalMember(
      workspaceId: workspace.id,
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
}
