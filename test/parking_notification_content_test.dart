import 'package:flutter_test/flutter_test.dart';
import 'package:pbl_parkops/features/parking/data/camera_feeds.dart';
import 'package:pbl_parkops/features/parking/data/dummy_parking_data.dart';
import 'package:pbl_parkops/features/parking/data/seed_zones.dart';
import 'package:pbl_parkops/features/parking/domain/entities/camera_inference_result.dart';
import 'package:pbl_parkops/features/parking/domain/entities/parking_zone.dart';
import 'package:pbl_parkops/features/settings/data/parking_notification_content.dart';

void main() {
  test('daily summary includes favorite lot count and every lot count', () {
    // The app's lots are its cameras (see dummy_parking_data.dart), so the
    // favorite lot id is a camera id, not an old hand-written "lot1".
    final favorite = seedZones.firstWhere(
      (zone) => zone.id == cameraFeeds[1].id,
    );
    final content = ParkingNotificationContent.fromZones(
      zones: seedZones,
      favoriteLotId: favorite.id,
    );

    expect(
      content.title,
      '${favorite.availableSlots} spaces available at ${favorite.name}',
    );
    // Every lot is listed in the body, not only the favorite one.
    for (final zone in seedZones) {
      expect(
        content.body,
        contains('${zone.name}: ${zone.availableSlots} available'),
      );
    }
  });

  test('daily summary rejects a favorite lot that is not in the data', () {
    expect(
      () => ParkingNotificationContent.fromZones(
        zones: seedZones,
        favoriteLotId: 'missing-lot',
      ),
      throwsArgumentError,
    );
  });

  test('live summary preserves the favorite-lot notification format', () {
    final zones = [
      for (final zone in seedZones)
        ParkingZone(
          id: zone.id,
          name: zone.id == cameraFeeds[1].id
              ? 'Renamed Tokyo Parking'
              : zone.name,
          location: zone.location,
          totalSlots: zone.totalSlots,
          availableSlots: zone.availableSlots,
          lastUpdated: zone.lastUpdated,
          cameraImageUrl: zone.cameraImageUrl,
        ),
    ];
    final content = ParkingNotificationContent.fromInferenceResults(
      results: [
        _mlResult(cameraFeeds[0].id, vehicles: 3, emptySpaces: 7),
        _mlResult(cameraFeeds[1].id, vehicles: 5, emptySpaces: 2),
      ],
      zones: zones,
      favoriteLotId: cameraFeeds[1].id,
    );

    expect(content.title, '2 spaces available at Renamed Tokyo Parking');
    expect(
      content.body,
      '${zones[0].name}: 7 available · Renamed Tokyo Parking: 2 available',
    );
  });

  test(
    'live summary ignores sample counts and requires a live favorite result',
    () {
      final content = ParkingNotificationContent.fromInferenceResults(
        results: [
          _mlResult(cameraFeeds[1].id, vehicles: 5, emptySpaces: 2),
          dummyInferenceFor(cameraFeeds[0].id),
        ],
        zones: seedZones,
        favoriteLotId: cameraFeeds[1].id,
      );

      expect(content.title, '2 spaces available at ${seedZones[1].name}');
      expect(content.body, '${seedZones[1].name}: 2 available');
      expect(
        () => ParkingNotificationContent.fromInferenceResults(
          results: [dummyInferenceFor(cameraFeeds[1].id)],
          zones: seedZones,
          favoriteLotId: cameraFeeds[1].id,
        ),
        throwsStateError,
      );
    },
  );
}

CameraInferenceResult _mlResult(
  String cameraId, {
  required int vehicles,
  required int emptySpaces,
}) {
  return CameraInferenceResult(
    cameraId: cameraId,
    vehicleCount: vehicles,
    emptySpaceCount: emptySpaces,
    processedAt: DateTime(2026, 11, 18, 8, 30),
    detections: const [],
    frameWidth: 640,
    frameHeight: 480,
    framePreview: null,
  );
}
