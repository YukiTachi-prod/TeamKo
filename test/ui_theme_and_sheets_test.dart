import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teamko/data/local_database.dart';
import 'package:teamko/ui/dashboard_page.dart';
import 'package:teamko/ui/flat_components.dart';
import 'package:teamko/ui/project_editor_dialog.dart';
import 'package:teamko/ui/settings_panel.dart';
import 'package:teamko/ui/task_editor_dialog.dart';
import 'package:teamko/ui/theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('theme.md design system tokens', () {
    test('light palette matches theme.md neutral zinc and semantic tokens', () {
      final p = TaskspaceTheme.paletteFor(Brightness.light);
      expect(p.background, const Color(0xFFFAFAFA));
      expect(p.surface, const Color(0xFFFFFFFF));
      expect(p.subtleSurface, const Color(0xFFF4F4F5));
      expect(p.border, const Color(0xFFE4E4E7));
      expect(p.borderStrong, const Color(0xFFD4D4D8));
      expect(p.textPrimary, const Color(0xFF09090B));
      expect(p.textSecondary, const Color(0xFF52525B));
      expect(p.textMuted, const Color(0xFF71717A));
      expect(p.accent, const Color(0xFF18181B));
      expect(p.accentForeground, const Color(0xFFFFFFFF));

      expect(p.successTone.foreground, const Color(0xFF15803D));
      expect(p.successTone.background, const Color(0xFFF0FDF4));
      expect(p.successTone.border, const Color(0xFFBBF7D0));

      expect(p.warningTone.foreground, const Color(0xFFB45309));
      expect(p.warningTone.background, const Color(0xFFFFFBEB));
      expect(p.warningTone.border, const Color(0xFFFDE68A));

      expect(p.errorTone.foreground, const Color(0xFFB91C1C));
      expect(p.errorTone.background, const Color(0xFFFEF2F2));
      expect(p.errorTone.border, const Color(0xFFFECACA));
    });

    test('dark palette matches theme.md precision zinc tokens', () {
      final p = TaskspaceTheme.paletteFor(Brightness.dark);
      expect(p.background, const Color(0xFF09090B));
      expect(p.surface, const Color(0xFF121215));
      expect(p.subtleSurface, const Color(0xFF18181B));
      expect(p.border, const Color(0xFF27272A));
      expect(p.textPrimary, const Color(0xFFFAFAFA));
      expect(p.textSecondary, const Color(0xFFA1A1AA));
    });

    test('radii follow theme.md sharp geometry', () {
      expect(TaskspaceTheme.badgeRadius, 4);
      expect(TaskspaceTheme.controlRadius, 6);
      expect(TaskspaceTheme.cardRadius, 8);
      expect(TaskspaceTheme.dialogRadius, 10);
      expect(TaskspaceTheme.sheetRadius, 10);
    });
  });

  group('left-sided two-thirds modal sheets', () {
    test('leftSideSheetWidth is always at least 2/3 of viewport width', () {
      for (final screenWidth in [360.0, 500.0, 768.0, 1024.0, 1440.0, 1920.0]) {
        final w = leftSideSheetWidth(screenWidth);
        expect(
          w,
          greaterThanOrEqualTo(screenWidth * (2 / 3)),
          reason: 'Expected sheet width >= 2/3 at $screenWidth',
        );
        expect(w, lessThanOrEqualTo(screenWidth));
      }
    });

    testWidgets(
      'task editor, project editor, and settings open on left edge at >= 2/3 width',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = await tester.runAsync(() => LocalDatabase.openInMemory());
        addTearDown(() => tester.runAsync(() => db!.close()));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [localDatabaseProvider.overrideWithValue(db!)],
            child: MaterialApp(
              theme: TaskspaceTheme.light(),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Column(
                    children: [
                      FilledButton(
                        onPressed: () =>
                            showTaskEditorSheet(context, onSaved: () {}),
                        child: const Text('Open Task Sheet'),
                      ),
                      FilledButton(
                        onPressed: () =>
                            showProjectEditorSheet(context, onSaved: () {}),
                        child: const Text('Open Project Sheet'),
                      ),
                      FilledButton(
                        onPressed: () => showSettingsSheet(context),
                        child: const Text('Open Settings Sheet'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        Future<void> verifySheet(String triggerLabel, String expectedTitle) async {
          await tester.tap(find.text(triggerLabel));
          await tester.pumpAndSettle();

          expect(find.text(expectedTitle), findsAtLeastNWidgets(1));
          final sheetFinder = find.byType(LeftSheetScaffold);
          expect(sheetFinder, findsOneWidget);

          final rect = tester.getRect(sheetFinder);
          expect(rect.left, closeTo(0.0, 2.0));
          expect(rect.width, greaterThanOrEqualTo(1200 * (2 / 3) - 2.0));

          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
        }

        await verifySheet('Open Task Sheet', 'Create task');
        await verifySheet('Open Project Sheet', 'Create project');
        await verifySheet('Open Settings Sheet', 'Settings');
      },
    );

    testWidgets(
      'DashboardPage overview is centered without card containers',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final now = DateTime(2026, 12, 9);
        final sampleTask = TaskRecord(
          id: 'task-1',
          workspaceId: 'ws-1',
          projectId: 'proj-1',
          projectName: 'Thesis Prototype',
          title: 'Finalize system architecture',
          description: '',
          status: 'in_progress',
          priority: 'high',
          dueAt: now.add(const Duration(days: 2)),
          createdAt: now,
          updatedAt: now,
          assigneeIds: const [],
          assigneeNames: const [],
        );
        final summary = DashboardSummary(
          workspaceId: 'ws-1',
          workspaceName: 'Personal Workspace',
          activeTasks: 4,
          completedTasks: 2,
          overdueTasks: 1,
          activeProjects: 2,
          upcomingTasks: [sampleTask],
          recentlyUpdatedTasks: [sampleTask],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              dashboardSummaryProvider.overrideWith((ref) async => summary),
              currentWorkspaceRoleProvider.overrideWith((ref) async => 'owner'),
            ],
            child: MaterialApp(
              theme: TaskspaceTheme.light(),
              home: const DashboardPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Overview'), findsOneWidget);
        expect(find.text('Finalize system architecture'), findsNWidgets(2));
        expect(find.byType(FlatCard), findsNothing);
        expect(find.byType(Card), findsNothing);
        expect(find.byType(FlatPill), findsNothing);

        final headingRect = tester.getRect(find.text('Overview'));
        expect(headingRect.left, greaterThan(200));
      },
    );
  });
}
