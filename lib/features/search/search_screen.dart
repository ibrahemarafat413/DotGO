import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/utils/format.dart';
import 'choose_area_screen.dart';
import 'results_screen.dart';

/// Use Case 3: search by origin, destination and date.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  Area? _from;
  Area? _to;
  DateTime _day = DateTime.now();

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _day = picked);
  }

  void _search() {
    if (_from == null || _to == null) {
      showInfo(context, 'Choose where you are going from and to.');
      return;
    }
    if (_from!.id == _to!.id) {
      showInfo(context, 'Origin and destination must be different.');
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => ResultsScreen(from: _from!, to: _to!, day: _day)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find a ride')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AreaField(label: 'From', area: _from, onPicked: (a) => setState(() => _from = a)),
          const SizedBox(height: 10),
          AreaField(label: 'To', area: _to, dark: true, onPicked: (a) => setState(() => _to = a)),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() {
                final t = _from;
                _from = _to;
                _to = t;
              }),
              icon: const Icon(Icons.swap_vert, size: 18),
              label: const Text('Swap'),
            ),
          ),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.calendar_today_outlined, color: AppColors.red),
              title: Text(fmtDay(_day), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Travel date'),
              trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
              onTap: _pickDay,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(onPressed: _search, icon: const Icon(Icons.search), label: const Text('Search trips')),
        ],
      ),
    );
  }
}
