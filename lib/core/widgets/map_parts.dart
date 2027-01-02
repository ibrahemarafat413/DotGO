import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../data/areas.dart';
import '../services/location_service.dart';

extension AreaPoint on Area {
  LatLng get point => LatLng(lat, lng);
}

extension PosPoint on GeoPos {
  LatLng get point => LatLng(lat, lng);
}

/// OpenStreetMap tiles, toned down so routes and pins stand out.
class BaseTiles extends StatelessWidget {
  const BaseTiles({super.key});

  // 70% desaturated, slightly lifted.
  static const _calm = ColorFilter.matrix(<double>[
    0.449, 0.501, 0.050, 0, 8, //
    0.149, 0.801, 0.050, 0, 8, //
    0.149, 0.501, 0.350, 0, 8, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) => TileLayer(
        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        userAgentPackageName: 'com.dotgo.dotgo',
        maxNativeZoom: 19,
        tileBuilder: (_, tile, _) => ColorFiltered(colorFilter: _calm, child: tile),
      );
}

/// Required credit for OpenStreetMap data.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key, this.alignment = Alignment.bottomRight});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Align(
        alignment: alignment,
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration:
              BoxDecoration(color: Colors.white.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
          child: const Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 10, color: AppColors.muted)),
        ),
      );
}

/// A road drawn like a road: white casing under a green line.
List<Polyline> roadLines(List<LatLng> points) => [
      Polyline(points: points, strokeWidth: 9, color: Colors.white),
      Polyline(points: points, strokeWidth: 5, color: AppColors.primary),
    ];

/// Start ring and end dot, matching the lane line on the cards.
Marker startMarker(LatLng p) => Marker(
      point: p,
      width: 22,
      height: 22,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.primary, width: 5),
          boxShadow: _shadow,
        ),
      ),
    );

Marker endMarker(LatLng p) => Marker(
      point: p,
      width: 24,
      height: 24,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.accent,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.ink, width: 3),
          boxShadow: _shadow,
        ),
      ),
    );

/// Links a pinned point to the road between the two areas.
Polyline walkLine(LatLng a, LatLng b) => Polyline(
      points: [a, b],
      strokeWidth: 3.5,
      color: AppColors.primary,
      pattern: StrokePattern.dashed(segments: const [8, 7]),
    );

/// Where one passenger waits.
Marker pickupMarker(LatLng p, {String? label}) => Marker(
      point: p,
      width: 34,
      height: 34,
      child: Tooltip(
        message: label ?? 'Pickup point',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.ink, width: 2.5),
            boxShadow: _shadow,
          ),
          child: const Icon(Icons.person, color: AppColors.primary, size: 19),
        ),
      ),
    );

/// The user's own position, live: a blue dot inside its accuracy circle.
/// Watches the device only while [showMeProvider] is on and the map is on screen.
class LiveMeLayer extends ConsumerWidget {
  const LiveMeLayer({super.key});

  static const blue = Color(0xFF2F7BF6);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(showMeProvider) || !TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final fix = ref.watch(myLocationProvider).value;
    if (fix == null) return const SizedBox.shrink();
    final here = LatLng(fix.lat, fix.lng);
    return Stack(
      children: [
        CircleLayer(circles: [
          CircleMarker(
            point: here,
            radius: fix.accuracy.clamp(5, 2000),
            useRadiusInMeter: true,
            color: blue.withValues(alpha: 0.13),
            borderColor: blue.withValues(alpha: 0.35),
            borderStrokeWidth: 1,
          ),
        ]),
        MarkerLayer(markers: [meMarker(here)]),
      ],
    );
  }
}

Marker carMarker(LatLng p) => Marker(
      point: p,
      width: 42,
      height: 42,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.ink,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: _shadow,
        ),
        child: const Icon(Icons.directions_car, color: AppColors.accent, size: 20),
      ),
    );

Marker meMarker(LatLng p) => Marker(
      point: p,
      width: 22,
      height: 22,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0xFF2F7BF6),
          shape: BoxShape.circle,
          border: Border.fromBorderSide(BorderSide(color: Colors.white, width: 3)),
          boxShadow: _shadow,
        ),
      ),
    );

const _shadow = [BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 1))];

/// An area with its number of departures; a small dot when there are none.
Marker areaMarker(Area area, {required int count, required bool selected, required VoidCallback onTap}) {
  return Marker(
    point: area.point,
    width: selected ? 190 : 44,
    height: 44,
    child: Semantics(
      button: true,
      label: '${area.name}, $count trips',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: selected
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.ink, width: 2),
                    boxShadow: _shadow,
                  ),
                  child: Text(count > 0 ? '${area.name} · $count' : area.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.ink)),
                )
              : count == 0
                  ? Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2.5),
                      ),
                    )
                  : Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: _shadow,
                      ),
                      child: Text('$count',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
        ),
      ),
    ),
  );
}

/// The + and − buttons every map has. Inside a map's children no [map] is needed.
class ZoomButtons extends StatelessWidget {
  const ZoomButtons({super.key, this.map, this.axis = Axis.vertical});

  final MapController? map;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final controller = map ?? MapController.of(context);
    void zoom(double by) {
      final camera = controller.camera;
      controller.move(camera.center, (camera.zoom + by).clamp(9, 18));
    }

    return Flex(
      direction: axis,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        MapButton(icon: Icons.add, tooltip: 'Zoom in', onPressed: () => zoom(1)),
        MapButton(icon: Icons.remove, tooltip: 'Zoom out', onPressed: () => zoom(-1)),
      ],
    );
  }
}

/// Round white button that floats over a map.
class MapButton extends StatelessWidget {
  const MapButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.on = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool on;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          disabledBackgroundColor: Colors.white,
          foregroundColor: on ? LiveMeLayer.blue : AppColors.ink,
          fixedSize: const Size(44, 44),
          side: const BorderSide(color: AppColors.line),
        ),
        icon: Icon(icon, size: 21),
      );
}
