import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../app/theme.dart';
import '../../core/services/card_scanner.dart';
import '../../core/utils/format.dart';

/// Opens the scanner on a photo and returns the finished JPEG, or null.
Future<Uint8List?> scanCard(BuildContext context, Uint8List photo) {
  return Navigator.of(context, rootNavigator: true)
      .push<Uint8List>(MaterialPageRoute(builder: (_) => ScanScreen(photo: photo)));
}

/// Put the corners on the card, scan, check the result.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.photo});
  final Uint8List photo;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  img.Image? _photo;
  late Uint8List _shown;
  Quad _corners = const [];
  bool _found = false;
  img.Image? _scan;
  Uint8List? _jpeg;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final photo = await CardScanner.decode(widget.photo);
      final quad = CardScanner.find(photo);
      _shown = img.encodeJpg(photo, quality: 80);
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _found = quad != null;
        _corners = quad ?? CardScanner.middle(photo);
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      showInfo(context, 'This photo could not be opened. Try another one.');
      Navigator.of(context).pop();
    }
  }

  /// Shows the spinner first, because the work blocks the screen for a moment.
  Future<void> _work(img.Image Function() make) async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final scan = make();
    final jpeg = CardScanner.encode(scan);
    if (!mounted) return;
    setState(() {
      _scan = scan;
      _jpeg = jpeg;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _jpeg != null;
    return Scaffold(
      appBar: AppBar(title: Text(done ? 'Check the scan' : 'Scan your license')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    done
                        ? 'The name, number and dates must be easy to read.'
                        : _found
                            ? 'We found the card. Move a corner if it is not exact.'
                            : 'Drag the four corners onto the corners of the card.',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: _busy
                        ? const Center(child: CircularProgressIndicator())
                        : Center(
                            child: done
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.memory(_jpeg!, gaplessPlayback: true),
                                  )
                                : _CornerEditor(
                                    shown: _shown,
                                    width: _photo!.width.toDouble(),
                                    height: _photo!.height.toDouble(),
                                    corners: _corners,
                                    onChanged: (c) => setState(() => _corners = c),
                                  ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  if (!done)
                    FilledButton.icon(
                      onPressed: _busy || !CardScanner.isValid(_corners)
                          ? null
                          : () => _work(() => CardScanner.straighten(_photo!, _corners)),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan'),
                    )
                  else ...[
                    FilledButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(_jpeg),
                      child: const Text('Use this scan'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : () => setState(() => _jpeg = null),
                            icon: const Icon(Icons.crop, size: 19),
                            label: const Text('Corners'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy ? null : () => _work(() => CardScanner.turn(_scan!)),
                            icon: const Icon(Icons.rotate_right, size: 19),
                            label: const Text('Rotate'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The photo with four handles to drag.
class _CornerEditor extends StatelessWidget {
  const _CornerEditor({
    required this.shown,
    required this.width,
    required this.height,
    required this.corners,
    required this.onChanged,
  });

  final Uint8List shown;
  final double width;
  final double height;
  final Quad corners;
  final ValueChanged<Quad> onChanged;

  static const _names = ['Top left corner', 'Top right corner', 'Bottom right corner', 'Bottom left corner'];

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: width / height,
      child: LayoutBuilder(
        builder: (context, box) {
          final k = box.maxWidth / width;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: Image.memory(shown, fit: BoxFit.fill, gaplessPlayback: true)),
              Positioned.fill(
                child: CustomPaint(painter: _QuadPainter([for (final c in corners) Offset(c.x * k, c.y * k)])),
              ),
              for (final (i, c) in corners.indexed)
                Positioned(
                  left: c.x * k - 26,
                  top: c.y * k - 26,
                  child: Semantics(
                    label: _names[i],
                    child: GestureDetector(
                      key: ValueKey('corner$i'),
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: (d) {
                        final moved = [...corners];
                        moved[i] = math.Point(
                          (c.x + d.delta.dx / k).clamp(0, width - 1),
                          (c.y + d.delta.dy / k).clamp(0, height - 1),
                        );
                        onChanged(moved);
                      },
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Center(
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 5)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  const _QuadPainter(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final card = Path()..addPolygon(points, true);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(card, Offset.zero),
      Paint()..color = const Color(0x8807392D),
    );
    canvas.drawPath(
      card,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_QuadPainter old) => old.points != points;
}
