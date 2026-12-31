import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/dot_go_logo.dart';
import '../../core/widgets/map_parts.dart';

/// Opens the area picker and returns the chosen area (or null).
Future<Area?> pickArea(BuildContext context) {
  return Navigator.of(context, rootNavigator: true)
      .push<Area>(MaterialPageRoute(builder: (_) => const ChooseAreaScreen()));
}

/// Pick an area from the list (search box, popular chips) or on the map.
class ChooseAreaScreen extends StatefulWidget {
  const ChooseAreaScreen({super.key});

  @override
  State<ChooseAreaScreen> createState() => _ChooseAreaScreenState();
}

class _ChooseAreaScreenState extends State<ChooseAreaScreen> {
  String _query = '';
  bool _onMap = false;
  Area? _tapped;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose area'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _onMap = !_onMap),
            icon: Icon(_onMap ? Icons.list : Icons.map_outlined, size: 20),
            label: Text(_onMap ? 'List' : 'Map'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _onMap ? _map() : _list(),
    );
  }

  Widget _map() {
    final areas = [...kAreas.where((a) => a != _tapped), ?_tapped];
    return Stack(
      children: [
        FlutterMap(
          options: const MapOptions(
            initialCenter: LatLng(31.985, 35.885),
            initialZoom: 11.8,
            minZoom: 9,
            maxZoom: 17,
            interactionOptions: InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            const BaseTiles(),
            MarkerLayer(markers: [
              for (final a in areas)
                areaMarker(a, count: 0, selected: a == _tapped, onTap: () => setState(() => _tapped = a)),
            ]),
            const MapCredit(alignment: Alignment.topLeft),
          ],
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
                  child: _tapped == null
                      ? const Text('Tap a point on the map to choose an area.',
                          style: TextStyle(color: AppColors.muted))
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(_tapped!.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            Text(_tapped!.subtitle, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                            const SizedBox(height: 12),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(_tapped),
                              child: const Text('Use this area'),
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
          const SizedBox(height: 22),
          const SectionTitle('Popular'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final a in kAreas.where((a) => a.popular))
                ActionChip(label: Text(a.name), onPressed: () => Navigator.of(context).pop(a)),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const SectionTitle('All areas'),
        if (matches.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No area matches that search.', style: TextStyle(color: AppColors.muted))),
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
                    onTap: () => Navigator.of(context).pop(a),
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

  final Area? from;
  final Area? to;
  final ValueChanged<Area> onFrom;
  final ValueChanged<Area> onTo;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, Area? area, ValueChanged<Area> onPicked) => InkWell(
          onTap: () async {
            final a = await pickArea(context);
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
                  area?.name ?? 'Choose area',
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
                  vertical: true, start: AppColors.primary, dash: Color(0xFFB4C2BB), end: AppColors.accent),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(children: [row('From', from, onFrom), const Divider(height: 1), row('To', to, onTo)]),
          ),
          const SizedBox(width: 8),
          IconButton.outlined(
            tooltip: 'Swap from and to',
            onPressed: onSwap,
            style: IconButton.styleFrom(
                foregroundColor: AppColors.primary, side: const BorderSide(color: AppColors.line)),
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
  final Area? area;
  final ValueChanged<Area> onPicked;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: () async {
        final picked = await pickArea(context);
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
                  area?.name ?? 'Choose area',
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
