import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/license_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../license/license_field.dart';

/// Driver Use Case 2: vehicle and license details. Saving turns driver mode on.
class DriverSetupScreen extends ConsumerStatefulWidget {
  const DriverSetupScreen({super.key});

  @override
  ConsumerState<DriverSetupScreen> createState() => _DriverSetupScreenState();
}

class _DriverSetupScreenState extends ConsumerState<DriverSetupScreen> {
  final _form = GlobalKey<FormState>();
  Uint8List? _newLicense;
  bool _licenseMissing = false;
  late final TextEditingController _model;
  late final TextEditingController _color;
  late final TextEditingController _plate;
  int _seats = 4;
  bool _hasAC = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final d = ref.read(currentUserProvider).value?.driver ?? const {};
    _model = TextEditingController(text: d['carModel'] as String? ?? '');
    _color = TextEditingController(text: d['carColor'] as String? ?? '');
    _plate = TextEditingController(text: d['plateNumber'] as String? ?? '');
    _seats = (d['seatCapacity'] as num?)?.toInt() ?? 4;
    _hasAC = d['hasAC'] as bool? ?? true;
  }

  @override
  void dispose() {
    for (final c in [_model, _color, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider).value;
    if (user == null) return;
    final complete = _form.currentState!.validate();
    setState(() => _licenseMissing = _newLicense == null && user.driver?['hasLicense'] != true);
    if (!complete || _licenseMissing) return;
    final wasDriver = user.isDriver;
    setState(() => _busy = true);
    try {
      if (_newLicense != null) {
        await ref.read(licenseRepositoryProvider).save(user.uid, _newLicense!);
        ref.invalidate(myLicenseProvider);
      }
      await ref.read(userRepositoryProvider).saveDriver(
            user.uid,
            carModel: _model.text,
            carColor: _color.text,
            plateNumber: _plate.text,
            seatCapacity: _seats,
            hasAC: _hasAC,
          );
      if (!mounted) return;
      showInfo(context, wasDriver ? 'Vehicle updated.' : 'You are now a driver.');
      if (wasDriver) {
        closePage(context);
      } else {
        context.go(Routes.home);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(myLicenseProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle information')),
      body: SingleChildScrollView(
        padding: pagePadding(context, max: 440),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LicenseField(
                scan: _newLicense ?? saved.value,
                loading: _newLicense == null && saved.isLoading,
                missing: _licenseMissing,
                onScanned: (jpeg) => setState(() {
                  _newLicense = jpeg;
                  _licenseMissing = false;
                }),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _model,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Make & model',
                  hintText: 'Toyota Corolla 2021',
                  prefixIcon: Icon(Icons.directions_car_outlined),
                ),
                validator: _required,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _color,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Color', prefixIcon: Icon(Icons.palette_outlined)),
                validator: _required,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _plate,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Plate number', prefixIcon: Icon(Icons.pin_outlined)),
                validator: _required,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Expanded(child: Text('Passenger seats', style: TextStyle(fontWeight: FontWeight.w600))),
                  IconButton.filledTonal(
                    onPressed: _seats > 1 ? () => setState(() => _seats--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('$_seats',
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ),
                  IconButton.filledTonal(
                    onPressed: _seats < 6 ? () => setState(() => _seats++) : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: AppColors.primary,
                title: const Text('Air conditioning', style: TextStyle(fontWeight: FontWeight.w600)),
                value: _hasAC,
                onChanged: (v) => setState(() => _hasAC = v),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}
