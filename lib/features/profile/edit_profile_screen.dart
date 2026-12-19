import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/repositories/auth_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/utils/format.dart';

/// Use Case 2: Manage Profile.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late String _gender;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider).value;
    _name = TextEditingController(text: user?.fullName ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _gender = user?.gender ?? 'male';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider).value;
    if (user == null || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(userRepositoryProvider)
          .updateProfile(user.uid, fullName: _name.text, phone: _phone.text, gender: _gender);
      if (!mounted) return;
      showInfo(context, 'Profile updated.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Enter your full name' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.phone_outlined)),
                validator: (v) {
                  final s = (v ?? '').replaceAll(RegExp(r'[\s-]'), '');
                  final ok = RegExp(r'^(07\d{8}|\+9627\d{8}|009627\d{8})$').hasMatch(s);
                  return ok ? null : 'Enter a Jordanian mobile number (07X XXX XXXX)';
                },
              ),
              const SizedBox(height: 20),
              const Text('Gender', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final g in const [('male', 'Male'), ('female', 'Female')]) ...[
                    Expanded(
                      child: ChoiceChip(
                        label: SizedBox(width: double.infinity, child: Center(child: Text(g.$2))),
                        selected: _gender == g.$1,
                        selectedColor: AppColors.redSoft,
                        onSelected: (_) => setState(() => _gender = g.$1),
                      ),
                    ),
                    if (g.$1 == 'male') const SizedBox(width: 12),
                  ],
                ],
              ),
              const SizedBox(height: 28),
              FilledButton(onPressed: _busy ? null : _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}
