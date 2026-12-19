import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/data/areas.dart';

/// Opens the area picker and returns the chosen area (or null).
Future<Area?> pickArea(BuildContext context) {
  return Navigator.of(context, rootNavigator: true)
      .push<Area>(MaterialPageRoute(builder: (_) => const ChooseAreaScreen()));
}

/// Mockup p.37: search box, popular chips, full list.
class ChooseAreaScreen extends StatefulWidget {
  const ChooseAreaScreen({super.key});

  @override
  State<ChooseAreaScreen> createState() => _ChooseAreaScreenState();
}

class _ChooseAreaScreenState extends State<ChooseAreaScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final matches = kAreas
        .where((a) => q.isEmpty || a.name.toLowerCase().contains(q) || a.subtitle.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Choose Area')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            autofocus: false,
            decoration: const InputDecoration(hintText: 'Search areas in Amman...', prefixIcon: Icon(Icons.search)),
            onChanged: (v) => setState(() => _query = v),
          ),
          if (q.isEmpty) ...[
            const SizedBox(height: 20),
            const _Label('POPULAR AREAS'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in kAreas.where((a) => a.popular))
                  ActionChip(
                    avatar: const Icon(Icons.place, size: 16, color: AppColors.red),
                    label: Text(a.name),
                    backgroundColor: Colors.white,
                    onPressed: () => Navigator.of(context).pop(a),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          const _Label('ALL AREAS · AMMAN'),
          if (matches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No area matches that search.', style: TextStyle(color: AppColors.muted))),
            ),
          for (final a in matches)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const CircleAvatar(
                  backgroundColor: AppColors.redSoft,
                  child: Icon(Icons.place_outlined, color: AppColors.red),
                ),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(a.subtitle),
                onTap: () => Navigator.of(context).pop(a),
              ),
            ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: 0.6)),
    );
  }
}

/// Tappable field that shows the chosen area.
class AreaField extends StatelessWidget {
  const AreaField({super.key, required this.label, required this.area, required this.onPicked, this.dark = false});

  final String label;
  final Area? area;
  final ValueChanged<Area> onPicked;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final picked = await pickArea(context);
          if (picked != null) onPicked(picked);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(Icons.circle, size: 10, color: dark ? AppColors.ink : AppColors.red),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                    Text(
                      area?.name ?? 'Choose area',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: area == null ? AppColors.muted : AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
