import '../domain/entities/parking_zone.dart';
import 'dummy_parking_data.dart';

/// UI-only placeholder data. Replace with real data once the backend is ready.
///
/// Zones are built from the camera feeds (see dummy_parking_data.dart) so a
/// "lot" and a "camera" are always the same thing, with the same name.
final List<ParkingZone> seedZones = buildDummyZones();
