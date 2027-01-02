import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/data/spot.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/dot_go_logo.dart';
import '../../core/widgets/map_parts.dart';

/// Opens the place picker and returns the chosen area or exact point (or null).
Future<Spot?> pickSpot(BuildContext context) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<Spot>(MaterialPageRoute(builder: (_) => const ChooseAreaScreen()));
}

/// Pick a place three ways: my current location, an exact point on the map, or
/// an area from the list.
class ChooseAreaScreen extends ConsumerStatefulWidget {
  const ChooseAreaScreen({super.key});

  @override
  ConsumerState<ChooseAreaScreen> createState() => _ChooseAreaScreenState();
}

class _ChooseAreaScreenState extends ConsumerState<ChooseAreaScreen> {
  static const _amman = LatLng(31.985, 35.885);
  final _map = MapController();
  String _query = '';
  bool _onMap = false;
  bool _locating = false;
  // Open on the user's own position when it is known.
  final _here = LocationService.last;
  late LatLng _centre = _here == null ? _amman : LatLng(_here.lat, _here.lng);

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<GeoPos?> _locate() async {
    setState(() => _locating = true);
    try {
      final p = await ref.read(locationServiceProvider).current();
      ref.read(showMeProvider.notifier).set(true);
      return p;
    } catch (e) {
      if (mounted) showError(context, e);
      return null;
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _useMine() async {
    final p = await _locate();
    if (p == null || !mounted) return;
    try {
      Navigator.of(context).pop(Spot.at(p.lat, p.lng));
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_onMap ? 'Pin the exact point' : 'Choose area'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _onMap = !_onMap),
            icon: Icon(_onMap ? Icons.list : Icons.map_outlined, size: 20),
            label: Text(_onMap ? 'List' : 'Map'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _onMap ? _mapView() : _list(),
    );
  }

  /// The pin stays in the middle and the map moves under it.
  Widget _mapView() {
    Spot? spot;
    String? problem;
    try {
      spot = Spot.at(_centre.latitude, _centre.longitude);
    } catch (e) {
      problem = friendlyError(e);
    }
    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _centre,
            initialZoom: _centre == _amman ? 12.5 : 15,
            minZoom: 9,
            maxZoom: 18,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onPositionChanged: (camera, _) {
              if (camera.center != _centre) setState(() => _centre = camera.center);
            },
            onTap: (_, p) => _map.move(p, _map.camera.zoom),
          ),
          children: [
            const BaseTiles(),
            MarkerLayer(
              markers: [
                for (final a in kAreas) areaMarker(a, count: 0, selected: false, onTap: () => _map.move(a.point, 14)),
              ],
            ),
            const LiveMeLayer(),
            const MapCredit(alignment: Alignment.topLeft),
          ],
        ),
        // The tip of the pin sits exactly on the centre of the map.
        const IgnorePointer(
          child: Center(
            child: Padding(
              padding: EdgeInsets.only(bottom: 44),
              child: Icon(
                Icons.location_on,
                size: 46,
                color: AppColors.ink,
                shadows: [Shadow(color: Color(0x55000000), blurRadius: 8)],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              MapButton(
                icon: Icons.my_location,
                tooltip: 'My location',
                onPressed: _locating
                    ? null
                    : () async {
                        final p = await _locate();
                        if (p != null && mounted) _map.move(LatLng(p.lat, p.lng), 16);
                      },
              ),
              const SizedBox(height: 8),
              ZoomButtons(map: _map),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            minimum: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AppCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        problem ?? 'Near ${spot!.area.name}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const Text(
                        'Move the map to put the pin on the exact place.',
                        style: TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: spot == null ? null : () => Navigator.of(context).pop(spot),
                        child: const Text('Use this point'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _list() {
    final q = _query.trim().toLowerCase();
    final matches = kAreas
        .where((a) => q.isEmpty || a.name.toLowerCase().contains(q) || a.subtitle.toLowerCase().contains(q))
        .toList();
    return ListView(
      padding: pagePadding(context, top: 8),
      children: [
        TextField(
          decoration: const InputDecoration(hintText: 'Search areas in Amman', prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() => _query = v),
        ),
        if (q.isEmpty) ...[
          const SizedBox(height: 14),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: _locating
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Icon(Icons.my_location, color: LiveMeLayer.blue),
                  title: const Text('My current location', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Uses your real position', style: TextStyle(fontSize: 12.5)),
                  onTap: _locating ? null : _useMine,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined, color: AppColors.primary),
                  title: const Text('Pin on the map', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Street, gate or building', style: TextStyle(fontSize: 12.5)),
                  onTap: () => setState(() => _onMap = true),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionTitle('Popular'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in kAreas.where((a) => a.popular))
                ActionChip(label: Text(a.name), onPressed: () => Navigator.of(context).pop(Spot.area(a))),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const SectionTitle('All areas'),
        if (matches.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text('No area matches that search.', style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, a) in matches.indexed) ...[
                  if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    title: Text(a.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                    subtitle: Text(a.subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    onTap: () => Navigator.of(context).pop(Spot.area(a)),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// The From and To rows joined by the lane line, with a swap button.
class FromToFields extends StatelessWidget {
  const FromToFields({
    super.key,
    required this.from,
    required this.to,
    required this.onFrom,
    required this.onTo,
    required this.onSwap,
  });

  final Spot? from;
  final Spot? to;
  final ValueChanged<Spot> onFrom;
  final ValueChanged<Spot> onTo;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, Spot? area, ValueChanged<Spot> onPicked) => InkWell(
      onTap: () async {
        final a = await pickSpot(context);
        if (a != null) onPicked(a);
      },
      child: SizedBox(
        height: 62,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            Text(
              area?.label ?? 'Choose area',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                color: area == null ? AppColors.muted : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      height: 125,
      child: Row(
        children: [
          const SizedBox(
            width: 14,
            height: 78,
            child: CustomPaint(
              painter: LanePainter(
                vertical: true,
                start: AppColors.primary,
                dash: Color(0xFFB4C2BB),
                end: AppColors.accent,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: Column(children: [row('From', from, onFrom), const Divider(height: 1), row('To', to, onTo)])),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: 'Swap from and to',
            onPressed: onSwap,
            style: IconButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.line),
            ),
            icon: const Icon(Icons.swap_vert, size: 20),
          ),
        ],
      ),
    );
  }
}

/// Tappable field that shows the chosen area.
class AreaField extends StatelessWidget {
  const AreaField({super.key, required this.label, required this.area, required this.onPicked});

  final String label;
  final Spot? area;
  final ValueChanged<Spot> onPicked;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: () async {
        final picked = await pickSpot(context);
        if (picked != null) onPicked(picked);
      },
      child: Row(
        children: [
          const Icon(Icons.trip_origin, size: 18, color: AppColors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                Text(
                  area?.label ?? 'Choose area',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: area == null ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
    );
  }
}
