import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/core/di.dart';
import 'package:pbl_parkops/features/parking/domain/entities/camera_inference_result.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_slot.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_zone.dart';
import 'package:pbl_parkops/features/parking/domain/repositories/parking_repository.dart';
import 'package:pbl_parkops/features/parking/presentation/providers/parking_providers.dart';

class _CountingParkingRepository implements ParkingRepository {
  int zoneSubscriptions = 0;
  int cameraSubscriptions = 0;

  @override
  Stream<List<ParkingZone>> watchZones() {
    zoneSubscriptions++;
    return const Stream.empty();
  }

  @override
  Stream<ParkingZone> watchZone(String zoneId) => const Stream.empty();

  @override
  Stream<List<ParkingSlot>> watchSlots(String zoneId) => const Stream.empty();

  @override
  Stream<CameraInferenceResult?> watchCameraInference(String cameraId) {
    cameraSubscriptions++;
    return const Stream.empty();
  }
}

void main() {
  test('parking streams restart when the signed-in user changes', () async {
    final authChanges = StreamController<String?>();
    addTearDown(authChanges.close);
    final repository = _CountingParkingRepository();
    final container = ProviderContainer(
      overrides: [
        parkingRepositoryProvider.overrideWithValue(repository),
        authUidProvider.overrideWith((ref) => authChanges.stream),
      ],
    );
    addTearDown(container.dispose);

    final cameraSub = container.listen(
      cameraInferenceStreamProvider('opentopia-17916'),
      (_, _) {},
    );
    final zonesSub = container.listen(zonesStreamProvider, (_, _) {});
    addTearDown(cameraSub.close);
    addTearDown(zonesSub.close);
    await pumpEventQueue();

    expect(repository.cameraSubscriptions, 1);
    expect(repository.zoneSubscriptions, 1);

    // Guest -> login: a new Firestore stream must be created with the
    // authenticated context instead of keeping the guest fallback cached.
    authChanges.add('user-1');
    await pumpEventQueue();
    expect(repository.cameraSubscriptions, 2);
    expect(repository.zoneSubscriptions, 2);

    // Logout: listeners must also switch back to the guest context.
    authChanges.add(null);
    await pumpEventQueue();
    expect(repository.cameraSubscriptions, 3);
    expect(repository.zoneSubscriptions, 3);
  });
}
