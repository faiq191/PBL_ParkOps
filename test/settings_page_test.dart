import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/core/providers.dart';
import 'package:pbl_parkops/features/parking/data/camera_feeds.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_zone.dart';
import 'package:pbl_parkops/features/parking/presentation/providers/parking_providers.dart';
import 'package:pbl_parkops/features/profile/data/models/user_profile.dart';
import 'package:pbl_parkops/features/profile/presentation/providers/profile_provider.dart';
import 'package:pbl_parkops/features/settings/data/settings_preference_keys.dart';
import 'package:pbl_parkops/features/settings/presentation/pages/settings_page.dart';
import 'package:pbl_parkops/routes.dart';
import 'package:pbl_parkops/widgets/parkops_app_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Static profile so the app bar never reaches Firebase in tests.
class _FakeProfile extends ProfileNotifier {
  @override
  UserProfile build() => UserProfile(
    name: 'Test User',
    email: 'test@example.com',
    bio: '',
    nim: '12345678',
  );
}

void main() {
  testWidgets('settings dropdown opens preferences and display controls', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          profileProvider.overrideWith(_FakeProfile.new),
          isGuestProvider.overrideWithValue(false),
          zonesStreamProvider.overrideWith((ref) => Stream.value(_testZones())),
        ],
        child: MaterialApp(
          routes: Routes.all,
          home: const Scaffold(
            appBar: ParkOpsAppBar(section: 'Homepage', title: 'ParkOps'),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Open profile menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Camera preferences'), findsOneWidget);
    expect(find.text('Detection overlay'), findsOneWidget);
    expect(find.text('Favorite lot'), findsOneWidget);
    expect(find.text('Current Firestore Lot Name'), findsOneWidget);
    expect(find.text('Daily notification'), findsOneWidget);
    expect(find.text('Send daily summary'), findsOneWidget);
    expect(find.text('Display'), findsOneWidget);
    expect(find.text('Theme preference'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
  });

  testWidgets('camera overlay and theme preference are saved locally', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          profileProvider.overrideWith(_FakeProfile.new),
          isGuestProvider.overrideWithValue(false),
          zonesStreamProvider.overrideWith((ref) => Stream.value(_testZones())),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('camera-overlay-setting')));
    await tester.pumpAndSettle();
    expect(
      preferences.getBool(SettingsPreferenceKeys.cameraOverlayEnabled),
      isFalse,
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      preferences.getBool(SettingsPreferenceKeys.darkModeSelected),
      isTrue,
    );
  });

  testWidgets('favorite lot label stays readable with a long selected name', (
    WidgetTester tester,
  ) async {
    const longLotName =
        'Parking lot with a very long name that should not squeeze the label';
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          profileProvider.overrideWith(_FakeProfile.new),
          isGuestProvider.overrideWithValue(false),
          zonesStreamProvider.overrideWith(
            (ref) => Stream.value(_testZones(name: longLotName)),
          ),
        ],
        child: const MaterialApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Favorite lot'), findsOneWidget);
    expect(find.text(longLotName), findsOneWidget);
    expect(tester.getSize(find.text('Favorite lot')).width, greaterThan(100));
    expect(tester.takeException(), isNull);
  });
}

List<ParkingZone> _testZones({String name = 'Current Firestore Lot Name'}) => [
  ParkingZone(
    id: defaultCameraId,
    name: name,
    location: 'Test location',
    totalSlots: 10,
    availableSlots: 5,
    lastUpdated: DateTime(2026),
    cameraImageUrl: '',
  ),
];
