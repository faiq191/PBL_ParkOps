import '../../parking/data/camera_feeds.dart';
import '../../parking/domain/entities/camera_inference_result.dart';
import '../../parking/domain/entities/parking_zone.dart';

class ParkingNotificationContent {
  const ParkingNotificationContent({required this.title, required this.body});

  final String title;
  final String body;

  factory ParkingNotificationContent.fromZones({
    required List<ParkingZone> zones,
    required String favoriteLotId,
  }) {
    final favoriteLot = zones.where((zone) => zone.id == favoriteLotId);
    if (favoriteLot.isEmpty) {
      throw ArgumentError.value(
        favoriteLotId,
        'favoriteLotId',
        'Must match a parking zone',
      );
    }
    final favorite = favoriteLot.first;
    final availability = zones
        .map((zone) => '${zone.name}: ${zone.availableSlots} available')
        .join(' · ');
    final spaceLabel = favorite.availableSlots == 1 ? 'space' : 'spaces';
    return ParkingNotificationContent(
      title:
          '${favorite.availableSlots} $spaceLabel available at ${favorite.name}',
      body: availability,
    );
  }

  factory ParkingNotificationContent.fromInferenceResults({
    required List<CameraInferenceResult> results,
    required List<ParkingZone> zones,
    required String favoriteLotId,
  }) {
    final favoriteZone = zones.where((zone) => zone.id == favoriteLotId);
    if (favoriteZone.isEmpty) {
      throw ArgumentError.value(
        favoriteLotId,
        'favoriteLotId',
        'Must match a parking zone',
      );
    }

    final liveResults = {
      for (final result in results)
        if (!result.isSample) result.cameraId: result,
    };
    final favoriteResult = liveResults[favoriteLotId];
    if (favoriteResult == null) {
      throw StateError(
        'No live ML result is available for the favorite parking lot yet.',
      );
    }

    final availability = cameraFeeds
        .where(
          (feed) =>
              liveResults.containsKey(feed.id) &&
              zones.any((zone) => zone.id == feed.id),
        )
        .map((feed) {
          final zone = zones.firstWhere((zone) => zone.id == feed.id);
          return '${zone.name}: ${liveResults[feed.id]!.emptySpaceCount} available';
        })
        .join(' · ');
    final spaceLabel = favoriteResult.emptySpaceCount == 1 ? 'space' : 'spaces';

    return ParkingNotificationContent(
      title:
          '${favoriteResult.emptySpaceCount} $spaceLabel available at ${favoriteZone.first.name}',
      body: availability,
    );
  }
}
