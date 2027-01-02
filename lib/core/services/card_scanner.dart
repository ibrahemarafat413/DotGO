import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

/// Four corners of the card in image pixels: top left, top right, bottom
/// right, bottom left.
typedef Quad = List<math.Point<double>>;

/// Turns a photo of a card into a flat scan, on the device itself: find the
/// card, straighten it, lift the contrast, compress.
abstract final class CardScanner {
  static const _longSide = 1200;

  /// Firestore takes at most 1 MB per document.
  static const maxBytes = 700 * 1024;

  /// Reads any photo the phone or browser can show, already turned upright.
  static Future<img.Image> decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final picture = (await codec.getNextFrame()).image;
    try {
      final data = await picture.toByteData(format: ui.ImageByteFormat.rawRgba);
      final full = img.Image.fromBytes(
          width: picture.width, height: picture.height, bytes: data!.buffer, numChannels: 4);
      final long = math.max(full.width, full.height);
      if (long <= 2000) return full;
      return img.copyResize(full,
          width: full.width * 2000 ~/ long, height: full.height * 2000 ~/ long, interpolation: img.Interpolation.average);
    } finally {
      picture.dispose();
      codec.dispose();
    }
  }

  /// A frame in the middle, for when the card is not found.
  static Quad middle(img.Image p) {
    final w = math.min(p.width * 0.86, p.height * 0.86 * 1.586), h = w / 1.586;
    final x = (p.width - w) / 2, y = (p.height - h) / 2;
    return [math.Point(x, y), math.Point(x + w, y), math.Point(x + w, y + h), math.Point(x, y + h)];
  }

  /// Finds a card that stands out from its background, or returns null. The
  /// background colour is read from the edge of the photo.
  static Quad? find(img.Image photo) {
    final k = 200 / math.max(photo.width, photo.height);
    final s = img.copyResize(photo,
        width: math.max(1, (photo.width * k).round()),
        height: math.max(1, (photo.height * k).round()),
        interpolation: img.Interpolation.average);
    final w = s.width, h = s.height;
    if (w < 20 || h < 20) return null;
    final r = <num>[], g = <num>[], b = <num>[];
    void add(int x, int y) {
      final c = s.getPixel(x, y);
      r.add(c.r);
      g.add(c.g);
      b.add(c.b);
    }

    for (var x = 0; x < w; x++) {
      add(x, 0);
      add(x, h - 1);
    }
    for (var y = 0; y < h; y++) {
      add(0, y);
      add(w - 1, y);
    }
    num mid(List<num> l) => (l..sort())[l.length ~/ 2];
    final br = mid(r), bg = mid(g), bb = mid(b);

    bool stands(int x, int y) {
      final c = s.getPixel(x, y);
      return (c.r - br).abs() + (c.g - bg).abs() + (c.b - bb).abs() > 75;
    }

    // The largest connected patch that is not background.
    final seen = Uint8List(w * h);
    var best = <int>[];
    for (var start = 0; start < w * h; start++) {
      if (seen[start] == 1 || !stands(start % w, start ~/ w)) continue;
      final patch = <int>[start];
      seen[start] = 1;
      for (var i = 0; i < patch.length; i++) {
        final x = patch[i] % w, y = patch[i] ~/ w;
        for (final (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final n = ny * w + nx;
          if (seen[n] == 1 || !stands(nx, ny)) continue;
          seen[n] = 1;
          patch.add(n);
        }
      }
      if (patch.length > best.length) best = patch;
    }
    if (best.length < w * h * 0.08) return null;

    math.Point<double> corner(num Function(int x, int y) score) {
      final p = best.reduce((a, b) => score(a % w, a ~/ w) >= score(b % w, b ~/ w) ? a : b);
      return math.Point((p % w + 0.5) / k, (p ~/ w + 0.5) / k);
    }

    final q = [
      corner((x, y) => -x - y),
      corner((x, y) => x - y),
      corner((x, y) => x + y),
      corner((x, y) => y - x),
    ];
    // A real card fills its four corners and has the shape of a card.
    final area = _area(q) * k * k;
    if (area < w * h * 0.08 || best.length < area * 0.6) return null;
    final (long, short) = _sides(q);
    if (short < 1 || long / short > 2.2 || long / short < 1.15) return null;
    return q;
  }

  static double _area(Quad q) {
    var a = 0.0;
    for (var i = 0; i < 4; i++) {
      final p = q[i], n = q[(i + 1) % 4];
      a += p.x * n.y - n.x * p.y;
    }
    return a.abs() / 2;
  }

  static (double, double) _sides(Quad q) {
    final across = (q[0].distanceTo(q[1]) + q[3].distanceTo(q[2])) / 2;
    final down = (q[0].distanceTo(q[3]) + q[1].distanceTo(q[2])) / 2;
    return across >= down ? (across, down) : (down, across);
  }

  /// Whether the corners make a proper four-sided shape, not a crossed one.
  static bool isValid(Quad q) {
    for (var i = 0; i < 4; i++) {
      final a = q[i], b = q[(i + 1) % 4], c = q[(i + 2) % 4];
      if ((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x) <= 0) return false;
    }
    return _area(q) > 400;
  }

  /// Flattens the card inside [q] and lifts the contrast, always landscape.
  static img.Image straighten(img.Image photo, Quad q) {
    final across = (q[0].distanceTo(q[1]) + q[3].distanceTo(q[2])) / 2;
    final down = (q[0].distanceTo(q[3]) + q[1].distanceTo(q[2])) / 2;
    final scale = math.min(_longSide / math.max(across, down), 2.0);
    final w = math.max(1, (across * scale).round()), h = math.max(1, (down * scale).round());

    // Perspective from the unit square to the four corners (Heckbert).
    final [p0, p1, p2, p3] = q;
    final sx = p0.x - p1.x + p2.x - p3.x, sy = p0.y - p1.y + p2.y - p3.y;
    final dx1 = p1.x - p2.x, dx2 = p3.x - p2.x, dy1 = p1.y - p2.y, dy2 = p3.y - p2.y;
    final det = dx1 * dy2 - dx2 * dy1;
    final gg = (sx * dy2 - dx2 * sy) / det, hh = (dx1 * sy - sx * dy1) / det;
    final a = p1.x - p0.x + gg * p1.x, b = p3.x - p0.x + hh * p3.x;
    final d = p1.y - p0.y + gg * p1.y, e = p3.y - p0.y + hh * p3.y;

    final out = img.Image(width: w, height: h);
    for (var y = 0; y < h; y++) {
      final v = (y + 0.5) / h;
      for (var x = 0; x < w; x++) {
        final u = (x + 0.5) / w, z = gg * u + hh * v + 1;
        final c = photo.getPixelInterpolate(
          ((a * u + b * v + p0.x) / z).clamp(0, photo.width - 1),
          ((d * u + e * v + p0.y) / z).clamp(0, photo.height - 1),
          interpolation: img.Interpolation.linear,
        );
        out.setPixelRgb(x, y, c.r, c.g, c.b);
      }
    }
    final flat = _lift(out);
    return h > w ? img.copyRotate(flat, angle: 90) : flat;
  }

  /// Stretches the tones so the darkest and lightest 1% reach black and white.
  static img.Image _lift(img.Image p) {
    final count = List.filled(256, 0);
    for (final c in p) {
      count[c.luminance.round().clamp(0, 255)]++;
    }
    final cut = p.width * p.height ~/ 100;
    int edge(Iterable<int> from) {
      var n = 0;
      return from.firstWhere((i) => (n += count[i]) > cut, orElse: () => from.last);
    }

    final lo = edge(Iterable.generate(256)), hi = edge(Iterable.generate(256, (i) => 255 - i));
    if (hi - lo < 40) return p;
    final k = 255 / (hi - lo);
    for (final c in p) {
      c.setRgb(((c.r - lo) * k).clamp(0, 255), ((c.g - lo) * k).clamp(0, 255), ((c.b - lo) * k).clamp(0, 255));
    }
    return p;
  }

  static img.Image turn(img.Image scan) => img.copyRotate(scan, angle: 90);

  /// JPEG, made smaller until it fits in the database.
  static Uint8List encode(img.Image scan) {
    var image = scan;
    for (var quality = 85;; quality -= 15) {
      final bytes = img.encodeJpg(image, quality: quality);
      if (bytes.length <= maxBytes) return bytes;
      if (quality <= 40) {
        image = img.copyResize(image, width: image.width * 2 ~/ 3);
        quality = 85;
      }
    }
  }
}
