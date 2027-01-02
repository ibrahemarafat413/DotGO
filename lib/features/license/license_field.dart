import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/utils/format.dart';
import 'scan_screen.dart';

/// Camera or gallery. Returns null when the user backs out.
typedef PhotoPicker = Future<Uint8List?> Function(ImageSource source);

final photoPickerProvider = Provider<PhotoPicker>((ref) => (source) async {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 2400, maxHeight: 2400);
      return file?.readAsBytes();
    });

/// The driving license as a scanned photo, in place of a typed number.
class LicenseField extends ConsumerWidget {
  const LicenseField({
    super.key,
    required this.scan,
    required this.loading,
    required this.missing,
    required this.onScanned,
  });

  final Uint8List? scan;
  final bool loading;

  /// Save was pressed without a license.
  final bool missing;
  final ValueChanged<Uint8List> onScanned;

  Future<void> _pick(BuildContext context, WidgetRef ref, ImageSource source) async {
    try {
      final photo = await ref.read(photoPickerProvider)(source);
      if (photo == null || !context.mounted) return;
      final scanned = await scanCard(context, photo);
      if (scanned != null) onScanned(scanned);
    } catch (_) {
      if (context.mounted) {
        showInfo(
          context,
          source == ImageSource.camera
              ? 'The camera could not be opened. Allow it, or choose a photo.'
              : 'The photo could not be opened. Try another one.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: missing ? AppColors.danger : AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.badge_outlined, color: AppColors.muted),
              const SizedBox(width: 12),
              const Expanded(child: Text('Driving license', style: TextStyle(fontWeight: FontWeight.w600))),
              if (scan != null) const Icon(Icons.check_circle, color: AppColors.accepted, size: 21),
            ],
          ),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 1.586,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ColoredBox(
                color: AppColors.surface,
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : scan != null
                        ? Image.memory(scan!, fit: BoxFit.contain, semanticLabel: 'Your scanned license')
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.document_scanner_outlined, size: 38, color: AppColors.muted),
                              SizedBox(height: 8),
                              Text('Lay it on a dark, plain surface', style: TextStyle(color: AppColors.muted)),
                            ],
                          ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(context, ref, ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 19),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(context, ref, ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 19),
                  label: const Text('Photos'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            missing ? 'Scan your license to continue.' : 'Other users never see this photo.',
            style: TextStyle(fontSize: 12.5, color: missing ? AppColors.danger : AppColors.muted),
          ),
        ],
      ),
    );
  }
}
