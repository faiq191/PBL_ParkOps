import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di.dart';
import '../../data/camera_feeds.dart';
import '../../domain/entities/camera_feed.dart';
import '../../domain/entities/camera_inference_result.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_zone.dart';

/// Signed-in Firebase user id, or null for guests. Firestore security rules
/// depend on this user, so data streams must restart whenever it changes;
/// otherwise a guest's permission error stays cached after login until the
/// whole app is restarted.
final authUidProvider = StreamProvider<String?>((ref) {
  return ref
      .watch(firebaseAuthProvider)
      .authStateChanges()
      .map((user) => user?.uid);
});

// Stream of all parking zones (realtime from Firestore)
final zonesStreamProvider = StreamProvider<List<ParkingZone>>((ref) {
  ref.watch(authUidProvider.select((state) => state.value));
  return ref.watch(parkingRepositoryProvider).watchZones();
});

// Zones as a plain list (empty while loading or after an error) — used by
// widgets that render lists and already handle the empty case.
final zonesListProvider = Provider<List<ParkingZone>>((ref) {
  return ref.watch(zonesStreamProvider).value ?? const <ParkingZone>[];
});

/// Kept for compatibility: a lot is a camera, so picking a lot picks the
/// camera (see [selectedCameraIdProvider]).
class SelectedZoneId extends Notifier<String?> {
  @override
  String? build() => ref.watch(selectedCameraIdProvider);

  void select(String zoneId) =>
      ref.read(selectedCameraIdProvider.notifier).select(zoneId);
}

final selectedZoneIdProvider = NotifierProvider<SelectedZoneId, String?>(
  SelectedZoneId.new,
);

/// The zone matching the currently selected camera.
final selectedZoneProvider = Provider<ParkingZone?>((ref) {
  final zones = ref.watch(zonesListProvider);
  if (zones.isEmpty) return null;
  final selectedId = ref.watch(selectedCameraIdProvider);
  for (final zone in zones) {
    if (zone.id == selectedId) return zone;
  }
  return zones.first;
});

class SelectedCameraId extends Notifier<String> {
  @override
  String build() => defaultCameraId;

  void select(String cameraId) {
    if (cameraFeeds.any((feed) => feed.id == cameraId)) state = cameraId;
  }
}

final selectedCameraIdProvider = NotifierProvider<SelectedCameraId, String>(
  SelectedCameraId.new,
);

final selectedCameraFeedProvider = Provider<CameraFeed>((ref) {
  final selectedId = ref.watch(selectedCameraIdProvider);
  return cameraFeeds.firstWhere((feed) => feed.id == selectedId);
});

// Stream of a single zone by its zone id
final zoneStreamProvider = StreamProvider.family<ParkingZone, String>((
  ref,
  zoneId,
) {
  ref.watch(authUidProvider.select((state) => state.value));
  return ref.watch(parkingRepositoryProvider).watchZone(zoneId);
});

// Stream of parking slots for a given zone
final slotsStreamProvider = StreamProvider.family<List<ParkingSlot>, String>((
  ref,
  zoneId,
) {
  ref.watch(authUidProvider.select((state) => state.value));
  return ref.watch(parkingRepositoryProvider).watchSlots(zoneId);
});

final cameraInferenceStreamProvider =
    StreamProvider.family<CameraInferenceResult?, String>((ref, cameraId) {
      ref.watch(authUidProvider.select((state) => state.value));
      return ref
          .watch(parkingRepositoryProvider)
          .watchCameraInference(cameraId);
    });
