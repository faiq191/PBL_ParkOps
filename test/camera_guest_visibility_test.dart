import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/core/di.dart';
import 'package:pbl_parkops/core/providers.dart';
import 'package:pbl_parkops/features/parking/data/camera_feeds.dart';
import 'package:pbl_parkops/features/parking/domain/entities/camera_inference_result.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_slot.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_zone.dart';
import 'package:pbl_parkops/features/parking/domain/repositories/parking_repository.dart';
import 'package:pbl_parkops/features/parking/presentation/pages/camera_pages.dart';
import 'package:pbl_parkops/features/parking/presentation/providers/parking_providers.dart';
import 'package:pbl_parkops/features/profile/data/models/user_profile.dart';
import 'package:pbl_parkops/features/profile/presentation/providers/profile_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeProfile extends ProfileNotifier {
  @override
  UserProfile build() => UserProfile(
    name: 'Test User',
    email: 'test@example.com',
    bio: '',
    nim: '12345678',
  );
}

class _CameraRepository implements ParkingRepository {
  _CameraRepository(this.result);

  final CameraInferenceResult result;

  @override
  Stream<CameraInferenceResult?> watchCameraInference(String cameraId) =>
      Stream.value(result);

  @override
  Stream<List<ParkingZone>> watchZones() => const Stream.empty();

  @override
  Stream<ParkingZone> watchZone(String zoneId) => const Stream.empty();

  @override
  Stream<List<ParkingSlot>> watchSlots(String zoneId) => const Stream.empty();
}

final _frameBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

CameraInferenceResult _liveResult() => CameraInferenceResult(
  cameraId: defaultCameraId,
  vehicleCount: 2,
  emptySpaceCount: 7,
  processedAt: DateTime.utc(2026, 12, 18, 8),
  detections: const [],
  frameWidth: 1,
  frameHeight: 1,
  framePreview: Uint8List.fromList(_frameBytes),
);

void main() {
  testWidgets('guest sees live camera data but not the camera frame', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          profileProvider.overrideWith(_FakeProfile.new),
          isGuestProvider.overrideWithValue(true),
          authUidProvider.overrideWith((ref) => Stream.value('test-user')),
          parkingRepositoryProvider.overrideWithValue(
            _CameraRepository(_liveResult()),
          ),
        ],
        child: const MaterialApp(home: CameraPages()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('7'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('Login to view the live camera'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byTooltip('Open camera feed'), findsNothing);
  });

  testWidgets('signed-in user can see the live camera frame', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          profileProvider.overrideWith(_FakeProfile.new),
          isGuestProvider.overrideWithValue(false),
          authUidProvider.overrideWith((ref) => Stream.value('test-user')),
          parkingRepositoryProvider.overrideWithValue(
            _CameraRepository(_liveResult()),
          ),
        ],
        child: const MaterialApp(home: CameraPages()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Login to view the live camera'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byTooltip('Open camera feed'), findsOneWidget);
  });
}
