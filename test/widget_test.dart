// Smoke test for the shared bottom navigation bar.
//
// The previous file was the untouched `flutter create` counter template, which
// tested a `MyApp` counter that does not exist in ParkOps. Replaced with a real
// behaviour test: tab labels, route switching, and the "already on this tab"
// guard introduced by the DV-3 route refactor.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/routes.dart';
import 'package:pbl_parkops/widgets/app_bottom_nav.dart';

Widget _host({required int currentIndex}) {
  return MaterialApp(
    routes: {
      Routes.camera: (_) => const Scaffold(body: Text('camera page')),
      Routes.map: (_) => const Scaffold(body: Text('map page')),
      Routes.info: (_) => const Scaffold(body: Text('info page')),
    },
    home: Scaffold(
      body: const Text('home page'),
      bottomNavigationBar: AppBottomNav(currentIndex: currentIndex),
    ),
  );
}

void main() {
  testWidgets('bottom nav shows the four tab labels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(currentIndex: 0));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Info'), findsOneWidget);
    expect(find.text('home page'), findsOneWidget);
  });

  testWidgets('tapping Map replaces the current page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(currentIndex: 0));

    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();

    expect(find.text('map page'), findsOneWidget);
    expect(find.text('home page'), findsNothing);
  });

  testWidgets('tapping the active tab keeps the current page', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(currentIndex: 0));

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    expect(find.text('home page'), findsOneWidget);
  });
}
