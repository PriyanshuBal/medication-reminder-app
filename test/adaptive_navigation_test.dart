import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medication_reminder_app/layout/adaptive_layout.dart';
import 'package:medication_reminder_app/layout/breakpoints.dart';
import 'package:medication_reminder_app/providers/medication_controller.dart';
import 'package:medication_reminder_app/screens/home_shell.dart';
import 'package:medication_reminder_app/services/storage_service.dart';
import 'package:medication_reminder_app/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<MedicationController> _createController() async {
  SharedPreferences.setMockInitialValues({});
  final controller = MedicationController(storageService: StorageService());
  await controller.initialize();
  return controller;
}

Future<void> _pumpHomeShell(
  WidgetTester tester, {
  required Size size,
  required MedicationController controller,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ChangeNotifierProvider<MedicationController>.value(
      value: controller,
      child: MaterialApp(
        theme: AppTheme.darkTheme(),
        home: const HomeShell(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('WindowSizeClass breakpoints match Material 3 contract', () {
    expect(AdaptiveBreakpoints.fromWidth(390), WindowSizeClass.compact);
    expect(AdaptiveBreakpoints.fromWidth(599), WindowSizeClass.compact);
    expect(AdaptiveBreakpoints.fromWidth(600), WindowSizeClass.medium);
    expect(AdaptiveBreakpoints.fromWidth(673), WindowSizeClass.medium);
    expect(AdaptiveBreakpoints.fromWidth(839), WindowSizeClass.medium);
    expect(AdaptiveBreakpoints.fromWidth(840), WindowSizeClass.expanded);
    expect(AdaptiveBreakpoints.fromWidth(1194), WindowSizeClass.expanded);
    expect(AdaptiveBreakpoints.fromWidth(1280), WindowSizeClass.expanded);
  });

  testWidgets('destinations and routes are identical across all 3 size classes',
      (tester) async {
    final controller = await _createController();
    final expectedRoutes = ['/today', '/medications', '/history'];
    final expectedLabels = ['TODAY', 'MEDS', 'HISTORY'];

    // Verify canonical destination descriptor list.
    expect(
      adaptiveDestinations.map((d) => d.routeName).toList(),
      expectedRoutes,
    );
    expect(
      adaptiveDestinations.map((d) => d.label).toList(),
      expectedLabels,
    );

    // Compact: NavigationBar
    await _pumpHomeShell(
      tester,
      size: const Size(390, 844),
      controller: controller,
    );
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    final compactNav = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(
      compactNav.destinations
          .cast<NavigationDestination>()
          .map((d) => d.label)
          .toList(),
      expectedLabels,
    );
    expect(
      compactNav.destinations
          .cast<NavigationDestination>()
          .map((d) => (d.icon as Icon).icon)
          .toList(),
      adaptiveDestinations.map((d) => d.icon).toList(),
    );
    expect(tester.takeException(), isNull);

    // Medium: collapsed NavigationRail
    await _pumpHomeShell(
      tester,
      size: const Size(768, 1024),
      controller: controller,
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    final mediumRail =
        tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(mediumRail.extended, isFalse);
    expect(
      mediumRail.destinations.map((d) => (d.label as Text).data).toList(),
      expectedLabels,
    );
    expect(
      mediumRail.destinations.map((d) => (d.icon as Icon).icon).toList(),
      adaptiveDestinations.map((d) => d.icon).toList(),
    );
    expect(tester.takeException(), isNull);

    // Expanded: extended NavigationRail
    await _pumpHomeShell(
      tester,
      size: const Size(1280, 800),
      controller: controller,
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    final expandedRail =
        tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(expandedRail.extended, isTrue);
    expect(
      expandedRail.destinations.map((d) => (d.label as Text).data).toList(),
      expectedLabels,
    );
    expect(
      expandedRail.destinations.map((d) => (d.icon as Icon).icon).toList(),
      adaptiveDestinations.map((d) => d.icon).toList(),
    );
    expect(tester.takeException(), isNull);
  });
}
