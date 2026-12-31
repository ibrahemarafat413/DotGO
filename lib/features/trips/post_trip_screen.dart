import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/data/areas.dart';
import '../../core/data/spot.dart';
import '../../core/models/trip.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/trip_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/trip_map.dart';
import '../search/choose_area_screen.dart';

/// Driver Use Case 3: Post a Trip (FR-4, FR-11, FR-12).
class PostTripScreen extends ConsumerStatefulWidget {
  const PostTripScreen({super.key, this.like});

  /// An earlier trip to post again, with a new date.
  final Trip? like;

  @override
  ConsumerState<PostTripScreen> createState() => _PostTripScreenState();
}

class _PostTripScreenState extends ConsumerState<PostTripScreen> {
  final _price = TextEditingController(text: '2');
  final _note = TextEditingController();
  Spot? _from;
  Spot? _to;
  late DateTime _when;
  late int _seats;
  late int _capacity;
  bool _smoking = false;
  late String _passengerGender;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider).value;
    _capacity = user?.seatCapacity ?? 4;
    _seats = _capacity > 3 ? 3 : _capacity;
    _passengerGender = user?.passengerGenderPref ?? 'any';
    final t = DateTime.now().add(const Duration(hours: 1));
    _when = DateTime(t.year, t.month, t.day, t.hour, (t.minute ~/ 15) * 15);
    final like = widget.like;
    if (like != null) {
      Spot? spot(String areaId, ({double lat, double lng})? at) {
        final area = areaById(areaId);
        return at != null ? Spot.at(at.lat, at.lng) : (area == null ? null : Spot.area(area));
      }

      _from = spot(like.originAreaId, like.startPoint);
      _to = spot(like.destAreaId, like.endPoint);
      _seats = like.totalSeats.clamp(1, _capacity);
      _price.text = fmtPrice(like.pricePerSeat).split(' ').first;
      _note.text = like.note;
      _smoking = like.smokingAllowed;
      _passengerGender = like.passengerGender;
      // The same time of day, on the next day it is still ahead.
      final old = like.departureTime;
      _when = DateTime(t.year, t.month, t.day, old.hour, old.minute);
      if (!_when.isAfter(DateTime.now())) _when = DateTime(t.year, t.month, t.day + 1, old.hour, old.minute);
    }
  }

  @override
  void dispose() {
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (d != null) setState(() => _when = DateTime(d.year, d.month, d.day, _when.hour, _when.minute));
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when));
    if (t != null) setState(() => _when = DateTime(_when.year, _when.month, _when.day, t.hour, t.minute));
  }

  Future<void> _submit() async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    if (_from == null || _to == null) {
      showInfo(context, 'Choose the origin and destination.');
      return;
    }
    final price = double.tryParse(_price.text.trim());
    if (price == null || price < 0 || price > 50) {
      showInfo(context, 'Enter a price per seat between 0 and 50 JD.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(tripRepositoryProvider)
          .createTrip(
            driver: user,
            origin: _from!.area,
            dest: _to!.area,
            startPoint: _from!.point,
            endPoint: _to!.point,
            departureTime: _when,
            seats: _seats,
            pricePerSeat: price,
            smokingAllowed: _smoking,
            passengerGender: _passengerGender,
            note: _note.text,
          );
      if (!mounted) return;
      showInfo(context, 'Trip posted.');
      closePage(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post a trip')),
      body: ListView(
        padding: pagePadding(context),
        children: [
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FromToFields(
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
          ),
          if (_from?.exact ?? false)
            const Padding(
              padding: EdgeInsets.only(top: 8, left: 4),
              child: Text('Passengers will see your starting point. Pick a public place, not your home.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ),
          if (_from != null && _to != null && _from!.area.id != _to!.area.id) ...[
            const SizedBox(height: 10),
            RouteMap.spots(from: _from!, to: _to!),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PickerTile(
                  icon: Icons.calendar_today_outlined,
                  label: 'Date',
                  value: fmtDay(_when),
                  onTap: _pickDate,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerTile(icon: Icons.schedule, label: 'Time', value: fmtTime(_when), onTap: _pickTime),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text('Available seats', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              IconButton.filledTonal(
                onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 40,
                child: Text(
                  '$_seats',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton.filledTonal(
                onPressed: _seats < _capacity ? () => setState(() => _seats++) : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,2}\.?\d{0,2}'))],
            decoration: const InputDecoration(
              labelText: 'Cost share per seat',
              suffixText: 'JD',
              helperText: 'Paid in cash to you. Dot Go takes no fee.',
              prefixIcon: Icon(Icons.payments_outlined),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeTrackColor: AppColors.primary,
            title: const Text('Smoking allowed', style: TextStyle(fontWeight: FontWeight.w600)),
            value: _smoking,
            onChanged: (v) => setState(() => _smoking = v),
          ),
          const Text('Passengers', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'any', label: Text('Any')),
              ButtonSegment(value: 'male', label: Text('Male only')),
              ButtonSegment(value: 'female', label: Text('Female only')),
            ],
            selected: {_passengerGender},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _passengerGender = s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLines: 2,
            maxLength: 140,
            decoration: const InputDecoration(labelText: 'Note for passengers (optional)'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                : const Text('Post trip'),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}
