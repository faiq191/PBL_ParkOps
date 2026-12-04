import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../routes.dart';
import '../../../../theme/app_colors.dart';
import '../../../../widgets/app_bottom_nav.dart';
import '../../../../widgets/parkops_app_bar.dart';
import '../../data/camera_feeds.dart';
import '../../data/dummy_parking_data.dart';
import '../../domain/entities/camera_feed.dart';
import '../../domain/entities/parking_slot.dart';
import '../../domain/entities/camera_inference_result.dart';
import '../providers/parking_providers.dart';
import '../widgets/format_time.dart';
import '../widgets/lot_chips.dart';
import '../widgets/placeholder_bays.dart';

/// Map tab. Laid out like the Camera tab: a lot-picker card, a row of
/// Available / Occupied / Total stat cards, an info card, and a button that
/// jumps to the other tab.
class MapPages extends ConsumerWidget {
  const MapPages({super.key});

  static const _cols = 12; // bays per row in the grid

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Same selection and same counts as the Camera tab: the lot IS the
    // camera, so switching here also switches there.
    final feed = ref.watch(selectedCameraFeedProvider);
    final inference = ref.watch(cameraInferenceStreamProvider(feed.id));
    final result = inference.asData?.value ?? dummyInferenceFor(feed.id);

    // Real per-bay data (slots/<cameraId>) when it exists, otherwise a bay
    // grid generated from the exact Available/Occupied counts of the camera.
    final slots =
        ref.watch(slotsStreamProvider(feed.id)).value ?? const <ParkingSlot>[];
    final occupied = slots.isNotEmpty
        ? [for (final slot in slots) slot.isOccupied]
        : derivePlaceholderOccupancy(
            total: result.emptySpaceCount + result.vehicleCount,
            available: result.emptySpaceCount,
          );

    return Scaffold(
      backgroundColor: context.palette.paper,
      appBar: const ParkOpsAppBar(section: 'Map', title: 'Find Your Space'),
      body: _buildBody(context, ref, feed, result, occupied, slots.isNotEmpty),
      bottomNavigationBar: const AppBottomNav(currentIndex: 2),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    CameraFeed feed,
    CameraInferenceResult result,
    List<bool> occupied,
    bool hasRealBays,
  ) {
    // Stats come from the same list that draws the grid, so the numbers and
    // the bays on screen always agree.
    final total = occupied.length;
    final occupiedCount = occupied.where((o) => o).length;
    final available = total - occupiedCount;
    final palette = context.palette;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        _mapCard(context, ref, feed, occupied),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: StatCard(
                value: available.toString(),
                label: 'Available',
                color: AppColors.teal,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                value: occupiedCount.toString(),
                label: 'Occupied',
                color: AppColors.full,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                value: total.toString(),
                label: 'Total bays',
                color: palette.navy,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _infoCard(context, result, occupied, hasRealBays),
        const SizedBox(height: 16),
        _cameraButton(context),
      ],
    );
  }

  Widget _mapCard(
    BuildContext context,
    WidgetRef ref,
    CameraFeed feed,
    List<bool> occupied,
  ) {
    final location = dummyStatsFor(feed.id).location;
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
            child: Row(
              children: [
                Icon(Icons.map_outlined, color: palette.navy, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Lot picker: switching lots swaps the bay grid and the
                      // counts to the chosen lot.
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: feed.id,
                          isExpanded: true,
                          isDense: true,
                          borderRadius: BorderRadius.circular(10),
                          icon: Icon(
                            Icons.keyboard_arrow_down,
                            color: palette.navy,
                          ),
                          // Same list, same names as the Camera tab dropdown.
                          items: [
                            for (final item in cameraFeeds)
                              DropdownMenuItem(
                                value: item.id,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.navy,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: (id) {
                            if (id != null) {
                              ref
                                  .read(selectedCameraIdProvider.notifier)
                                  .select(id);
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        location,
                        style: TextStyle(fontSize: 11, color: palette.mist),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Bay grid sits edge to edge in the card, like the camera preview.
          Container(
            width: double.infinity,
            color: palette.paper,
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                // Grid rows = total slots divided by columns, rounded up
                for (int r = 0; r < (occupied.length / _cols).ceil(); r++)
                  SizedBox(
                    height: 40,
                    child: Row(
                      children: [
                        for (int c = 0; c < _cols; c++)
                          Expanded(
                            child: r * _cols + c < occupied.length
                                ? _MapBay(
                                    index: r * _cols + c,
                                    occupied: occupied[r * _cols + c],
                                  )
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const _LegendDot(color: AppColors.ok, label: 'Available'),
                const SizedBox(width: 16),
                _LegendDot(color: palette.line, label: 'Occupied'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoCard(
    BuildContext context,
    CameraInferenceResult result,
    List<bool> occupied,
    bool hasRealBays,
  ) {
    final firstFree = occupied.indexOf(false);
    final isFull = firstFree == -1;

    final String heading = isFull
        ? 'This lot is full'
        : 'First free bay: ${firstFree + 1}';
    final IconData icon = isFull ? Icons.info_outline : Icons.near_me;
    final String detail = isFull
        ? 'No free bays right now. Pick another lot from the dropdown.'
        : hasRealBays
        ? 'Bay status updates automatically.'
        : result.isSample
        ? 'Showing sample data - same numbers as the Camera tab.'
        : 'Bay layout is generated from the camera counts.';
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: palette.navy, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  heading,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            result.processedAt == null
                ? detail
                : '$detail Last update: '
                      '${formatTimestamp(result.processedAt!)}.',
            style: TextStyle(fontSize: 11, color: palette.mist, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _cameraButton(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: () =>
            Navigator.of(context).pushReplacementNamed(Routes.camera),
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.navy,
          foregroundColor: palette.paper,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Row(
          children: [
            SizedBox(width: 6),
            Text(
              'View this area on camera',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            Spacer(),
            Icon(Icons.videocam_outlined, size: 20),
            SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class _MapBay extends StatelessWidget {
  final int index;
  final bool occupied;
  const _MapBay({required this.index, required this.occupied});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              'Bay ${index + 1}: ${occupied ? 'occupied' : 'available'}',
            ),
          ),
        ),
      child: Padding(
        padding: const EdgeInsets.all(1.5),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            // Free bays are solid green so they pop; occupied are muted grey.
            color: occupied ? context.palette.line : AppColors.ok,
          ),
          child: Center(
            child: occupied
                ? null
                : Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: context.palette.navy),
        ),
      ],
    );
  }
}
