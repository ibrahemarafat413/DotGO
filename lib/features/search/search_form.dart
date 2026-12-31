import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/data/spot.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import 'choose_area_screen.dart';
import 'results_screen.dart';

/// Use Case 3: search by origin, destination and date. Sits on the home screen.
class SearchForm extends StatefulWidget {
  const SearchForm({super.key});

  @override
  State<SearchForm> createState() => _SearchFormState();
}

class _SearchFormState extends State<SearchForm> {
  Spot? _from;
  Spot? _to;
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
    if (_from!.area.id == _to!.area.id) {
      showInfo(context, 'Origin and destination must be different.');
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(builder: (_) => ResultsScreen(from: _from!, to: _to!, day: _day)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          FromToFields(
            from: _from,
            to: _to,
            onFrom: (a) => setState(() => _from = a),
            onTo: (a) => setState(() => _to = a),
            onSwap: () => setState(() {
              final t = _from;
              _from = _to;
              _to = t;
            }),
          ),
          const Divider(height: 1),
          InkWell(
            onTap: _pickDay,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 14),
                  Expanded(child: Text(fmtDay(_day), style: const TextStyle(fontWeight: FontWeight.w500))),
                  const Text('Change', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FilledButton(onPressed: _search, child: const Text('Search trips')),
        ],
      ),
    );
  }
}
