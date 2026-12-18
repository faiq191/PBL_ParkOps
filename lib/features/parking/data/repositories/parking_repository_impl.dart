import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/failures.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/parking_zone.dart';
import '../../domain/entities/camera_inference_result.dart';
import '../../domain/repositories/parking_repository.dart';
import '../models/camera_inference_result_model.dart';
import '../models/parking_slot_model.dart';
import '../models/parking_zone_model.dart';
import '../dummy_parking_data.dart';
import '../seed_zones.dart';

/// Firestore-backed [ParkingRepository].
///
/// DI-1 fix: the Firestore instance is injected through the constructor
/// (instead of the old `FirebaseFirestore.instance` field initializer), so a
/// test can pass a fake. All Firestore exceptions are mapped to [Failure]
/// inside this class (CI-3) — raw errors never reach the UI.
class ParkingRepositoryImpl implements ParkingRepository {
  ParkingRepositoryImpl({required this.firestore});

  final FirebaseFirestore firestore;

  @override
  Stream<List<ParkingZone>> watchZones() async* {
    try {
      await for (final snapshot
          in firestore.collection('parking_zones').snapshots()) {
        final zones = [
          for (final doc in snapshot.docs)
            ParkingZoneModel.fromFirestore(doc.id, doc.data()).toEntity(),
        ];
        // Demo fallback: while 'parking_zones' is not seeded in Firestore,
        // serve the in-memory demo zones so the UI keeps working.
        yield zones.isNotEmpty ? zones : seedZones;
      }
    } on Object catch (e) {
      throw FirestoreFailure('Could not load parking zones', e);
    }
  }

  @override
  Stream<ParkingZone> watchZone(String zoneId) async* {
    try {
      await for (final doc in _watchZoneDoc(zoneId)) {
        // CI-3 fix: a deleted document used to crash on doc.data()! — skip
        // it instead and the stream simply stays on the last valid zone.
        final data = doc.data();
        if (data == null) continue;
        yield ParkingZoneModel.fromFirestore(doc.id, data).toEntity();
      }
    } on Object catch (e) {
      throw FirestoreFailure('Could not load zone "$zoneId"', e);
    }
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _watchZoneDoc(String zoneId) {
    return firestore.collection('parking_zones').doc(zoneId).snapshots();
  }

  @override
  Stream<List<ParkingSlot>> watchSlots(String zoneId) async* {
    try {
      await for (final snapshot
          in firestore
              .collection('parking_zones')
              .doc(zoneId)
              .collection('slots')
              .snapshots()) {
        yield [
          for (final doc in snapshot.docs)
            ParkingSlotModel.fromFirestore(doc.id, doc.data()).toEntity(),
        ];
      }
    } on Object catch (e) {
      throw FirestoreFailure('Could not load slots for zone "$zoneId"', e);
    }
  }

  @override
  Stream<CameraInferenceResult?> watchCameraInference(String cameraId) {
    // Demo fallback: until the ML worker publishes a result (or when
    // Firestore is unreachable) serve dummy counts for this camera, so every
    // screen shows the same numbers.
    //
    // Keep the stream alive across Firestore errors and retry instead of
    // letting the generator complete. A completed stream left the provider
    // stuck on the sample fallback until the app process was restarted.
    late final StreamController<CameraInferenceResult?> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? subscription;
    Timer? retryTimer;
    var closed = false;

    late void Function() listen;

    void scheduleRetry() {
      if (closed || retryTimer != null) return;
      retryTimer = Timer(const Duration(seconds: 5), () {
        retryTimer = null;
        listen();
      });
    }

    listen = () {
      if (closed) return;
      subscription = firestore
          .collection('camera_inference')
          .doc(cameraId)
          .snapshots()
          .listen(
            (snapshot) {
              if (closed) return;
              final data = snapshot.data();
              controller.add(
                data == null
                    ? dummyInferenceFor(cameraId)
                    : CameraInferenceResultModel.fromFirestore(
                        snapshot.id,
                        data,
                      ).toEntity(),
              );
            },
            onError: (Object _) {
              if (closed) return;
              controller.add(dummyInferenceFor(cameraId));
              subscription?.cancel();
              scheduleRetry();
            },
            onDone: scheduleRetry,
            cancelOnError: true,
          );
    };

    controller = StreamController<CameraInferenceResult?>(
      onListen: listen,
      onCancel: () {
        closed = true;
        retryTimer?.cancel();
        subscription?.cancel();
      },
    );
    return controller.stream;
  }
}
