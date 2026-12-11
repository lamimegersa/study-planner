import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_planner/core/state/app_providers.dart';
import 'package:study_planner/data/models/lesson_module.dart';
import 'package:study_planner/data/repositories/content_repository.dart';
import 'package:study_planner/data/repositories/storage_repository.dart';
import 'package:study_planner/features/create_plan/create_plan_screen.dart';
import 'package:study_planner/main.dart';

void main() {
  late StorageRepository storage;

  setUp(() {
    storage = StorageRepository.inMemory();
  });

  Widget buildApp({bool useGoogleFonts = false}) {
    return ProviderScope(
      overrides: [storageRepositoryProvider.overrideWithValue(storage)],
      child: StudyPlannerApp(useGoogleFonts: useGoogleFonts),
    );
  }

  void setLogicalSize(WidgetTester tester, Size logicalSize) {
    tester.view.physicalSize = logicalSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('Responsive layout across Phone, Tablet, and Desktop', () {
    testWidgets('Phone (<600px) renders Onboarding -> Home with bottom NavigationBar and zero overflow',
        (tester) async {
      setLogicalSize(tester, const Size(390, 844));

      await tester.pumpWidget(buildApp());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Study Planner'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Sam');
      await tester.tap(find.text('Start Studying'));
      await tester.pumpAndSettle();

      // Phone layout uses NavigationBar at bottom
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Hey, Sam'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tablet (800x1024) switches cleanly to NavigationRail with zero overflow', (tester) async {
      await storage.setOnboardingDone(true);
      await storage.setUserName('Taylor');
      setLogicalSize(tester, const Size(800, 1024));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Hey, Taylor'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Desktop (1280x800) shows persistent sidebar & master-detail plans layout with zero overflow',
        (tester) async {
      await storage.setOnboardingDone(true);
      await storage.setUserName('Alex');
      final repo = ContentRepository();
      final curricula = await tester.runAsync(() async {
        final py = await repo.loadCurriculum('python');
        final jv = await repo.loadCurriculum('java');
        return (py: py, jv: jv);
      });
      final py = curricula!.py;
      final jv = curricula.jv;

      setLogicalSize(tester, const Size(1280, 800));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Create two independent plans concurrently via Provider container
      final element = tester.element(find.byType(StudyPlannerApp));
      final container = ProviderScope.containerOf(element);
      await tester.runAsync(() async {
        await container.read(plansProvider.notifier).createPlan(curriculum: py, level: 'beginner', durationDays: 30);
        await container.read(plansProvider.notifier).createPlan(curriculum: jv, level: 'beginner', durationDays: 60);
      });
      await tester.pumpAndSettle();

      // Desktop uses sidebar instead of NavigationRail/NavigationBar
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);

      // Navigate to My Plans tab and verify Master-Detail renders Modules Timeline on right pane
      await tester.tap(find.text('My Plans'));
      await tester.pumpAndSettle();
      expect(find.text('Modules Timeline'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to CP Track, Stats, Assistant, Settings and ensure clean rendering
      for (final tab in ['CP Track', 'Stats', 'Assistant', 'Settings']) {
        await tester.tap(find.text(tab));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('Create Plan Ready vs Coming Soon Enforcement', () {
    testWidgets('Coming soon languages cannot be selected, while Ready languages allow proceeding',
        (tester) async {
      setLogicalSize(tester, const Size(900, 900));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [storageRepositoryProvider.overrideWithValue(storage)],
          child: const MaterialApp(home: CreatePlanScreen()),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      // Tapping TypeScript ("Coming soon") does NOT enable Continue
      final tsCard = find.byKey(const ValueKey('lang_card_typescript'));
      await tester.ensureVisible(tsCard);
      await tester.tap(tsCard);
      await tester.pumpAndSettle();
      expect(find.text('Choose your TypeScript level'), findsNothing);

      // Tapping Python ("Ready") enables Continue and advances to Step 2
      final pyCard = find.byKey(const ValueKey('lang_card_python'));
      await tester.ensureVisible(pyCard);
      await tester.tap(pyCard);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Choose your Python level'), findsOneWidget);
    });
  });

  group('Study Assistant Local RAG & Reschedule Agent', () {
    testWidgets('Assistant cites built-in lessons and executes reschedule intent', (tester) async {
      await storage.setOnboardingDone(true);
      await storage.setUserName('Dana');
      final repo = ContentRepository();
      final py = (await tester.runAsync(() => repo.loadCurriculum('python')))!;

      setLogicalSize(tester, const Size(1280, 800));

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(tester.element(find.byType(StudyPlannerApp)));
      await tester.runAsync(() => container.read(plansProvider.notifier).createPlan(
            curriculum: py,
            level: 'beginner',
            durationDays: 30,
            startDate: DateTime.now().subtract(const Duration(days: 5)),
          ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Assistant'));
      await tester.pumpAndSettle();

      // Trigger local RAG concept query
      await tester.tap(find.text('Explain Python decorators'));
      for (var i = 0; i < 40 && find.textContaining('Based on').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Study AI (Local RAG)'), findsAtLeastNWidgets(1));

      // Trigger agent reschedule
      await tester.tap(find.text('I missed 3 days, reschedule'));
      for (var i = 0; i < 30 && find.textContaining('Action applied: Rescheduled').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining('Action applied: Rescheduled'), findsOneWidget);
    });
  });

  group('Direct LessonModule Schema Helper', () {
    test('LessonModule serializes & deserializes cleanly', () {
      const m = LessonModule(
        id: 'm1',
        languageId: 'python',
        title: 'Intro',
        level: 'beginner',
        hours: 1.5,
        optional: false,
        objectives: ['O1'],
        sections: [],
        examples: [],
        exercises: [],
        quiz: [],
        cheatsheet: ['C1'],
      );
      final parsed = LessonModule.fromJson(m.toJson());
      expect(parsed.id, 'm1');
      expect(parsed.cheatsheet, ['C1']);
    });
  });
}
