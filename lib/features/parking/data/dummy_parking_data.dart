import '../domain/entities/camera_inference_result.dart';
import '../domain/entities/parking_zone.dart';
import 'camera_feeds.dart';

/// Dummy per-camera counts. This is the ONE place the demo numbers live, so
/// the Camera tab, Map tab, Home, Admin, Settings and the daily notification
/// all show the same lots with the same availability.
///
/// Each lot IS a camera: same id, same name (the camera title).
class DummyCameraStats {
  const DummyCameraStats({
    required this.available,
    required this.occupied,
    required this.location,
  });

  final int available;
  final int occupied;
  final String location;

  int get total => available + occupied;
}

const Map<String, DummyCameraStats> dummyCameraStats = {
  'opentopia-17916': DummyCameraStats(
    available: 3,
    occupied: 5,
    location: 'Osaka, Japan',
  ),
  'opentopia-17921': DummyCameraStats(
    available: 10,
    occupied: 30,
    location: 'Tokyo, Japan',
  ),
  'youtube-1vhtYFrjxBw': DummyCameraStats(
    available: 4,
    occupied: 8,
    location: 'Yamagata, Japan',
  ),
  'youtube-_1PfF1v9GJc': DummyCameraStats(
    available: 4,
    occupied: 8,
    location: 'Gunma, Japan',
  ),
};

const _fallbackStats = DummyCameraStats(
  available: 4,
  occupied: 8,
  location: 'Parking area',
);

DummyCameraStats dummyStatsFor(String cameraId) =>
    dummyCameraStats[cameraId] ?? _fallbackStats;

/// Dummy "ML result" used while the real worker has published nothing.
CameraInferenceResult dummyInferenceFor(String cameraId) {
  final stats = dummyStatsFor(cameraId);
  return CameraInferenceResult(
    cameraId: cameraId,
    vehicleCount: stats.occupied,
    emptySpaceCount: stats.available,
    processedAt: DateTime.now(),
    detections: const [],
    frameWidth: 0,
    frameHeight: 0,
    framePreview: null,
    isSample: true,
  );
}

/// Parking zones derived from the camera feeds: same id, same name.
List<ParkingZone> buildDummyZones() {
  return [
    for (var i = 0; i < cameraFeeds.length; i++)
      ParkingZone(
        id: cameraFeeds[i].id,
        name: cameraFeeds[i].title,
        location: dummyStatsFor(cameraFeeds[i].id).location,
        totalSlots: dummyStatsFor(cameraFeeds[i].id).total,
        availableSlots: dummyStatsFor(cameraFeeds[i].id).available,
        lastUpdated: DateTime.now(),
        cameraImageUrl: 'CAM ${(i + 1).toString().padLeft(2, '0')}',
      ),
  ];
}
