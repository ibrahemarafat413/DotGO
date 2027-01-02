import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dotgo/core/models/app_user.dart';
import 'package:dotgo/core/repositories/auth_repository.dart';
import 'package:dotgo/core/repositories/license_repository.dart';
import 'package:dotgo/core/services/card_scanner.dart';
import 'package:dotgo/features/license/license_field.dart';
import 'package:dotgo/features/license/scan_screen.dart';
import 'package:dotgo/features/profile/driver_setup_screen.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// A tilted light card on a dark table, with a red mark in its top left part
/// and a blue one in its bottom right part.
const _corners = [math.Point(180.0, 160.0), math.Point(820.0, 110.0), math.Point(860.0, 520.0), math.Point(140.0, 560.0)];

img.Image tablePhoto() {
  final p = img.Image(width: 1000, height: 700);
  img.fill(p, color: img.ColorRgb8(45, 38, 34));
  img.fillPolygon(p, vertices: [for (final c in _corners) img.Point(c.x, c.y)], color: img.ColorRgb8(205, 215, 205));
  img.fillRect(p, x1: 210, y1: 190, x2: 300, y2: 260, color: img.ColorRgb8(200, 30, 30));
  img.fillRect(p, x1: 720, y1: 430, x2: 810, y2: 490, color: img.ColorRgb8(30, 40, 200));
  return p;
}

void main() {
  test('finds a tilted card on a dark table', () {
    final q = CardScanner.find(tablePhoto())!;
    for (var i = 0; i < 4; i++) {
      expect(q[i].distanceTo(_corners[i]), lessThan(15), reason: 'corner $i');
    }
  });

  test('finds nothing on an empty table, and offers a frame in the middle', () {
    final empty = img.fill(img.Image(width: 900, height: 1200), color: img.ColorRgb8(90, 90, 90));
    expect(CardScanner.find(empty), isNull);
    expect(CardScanner.isValid(CardScanner.middle(empty)), isTrue);
  });

  test('straightens the card: no table left, marks in their own corners', () {
    final s = CardScanner.straighten(tablePhoto(), _corners);
    expect(s.width, greaterThan(s.height));
    for (final (x, y) in [(6, 6), (s.width - 7, 6), (s.width - 7, s.height - 7), (6, s.height - 7)]) {
      expect(s.getPixel(x, y).luminance, greaterThan(150), reason: '$x,$y');
    }
    final red = s.getPixel((s.width * 0.12).round(), (s.height * 0.16).round());
    final blue = s.getPixel((s.width * 0.87).round(), (s.height * 0.85).round());
    expect(red.r, greaterThan(red.b + 80));
    expect(blue.b, greaterThan(blue.r + 80));
  });

  test('crossed corners are refused', () {
    expect(CardScanner.isValid(_corners), isTrue);
    expect(CardScanner.isValid([_corners[1], _corners[0], _corners[2], _corners[3]]), isFalse);
  });

  test('the file always fits in the database, even for a noisy photo', () {
    final random = math.Random(1);
    final noise = img.Image(width: 1200, height: 1200);
    for (final c in noise) {
      c.setRgb(random.nextInt(256), random.nextInt(256), random.nextInt(256));
    }
    expect(CardScanner.encode(noise).length, lessThanOrEqualTo(CardScanner.maxBytes));
  });

  test('the newest scan is returned, stays out of Alerts, and ignores what others write', () async {
    final db = FakeFirebaseFirestore();
    final repo = LicenseRepository(db);
    expect(await repo.latest('d1'), isNull);
    await repo.save('d1', Uint8List.fromList([1]));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.save('d1', Uint8List.fromList([2]));
    final box = db.collection('users').doc('d1').collection('notifications');
    await box.add({
      'type': LicenseRepository.type, 'senderId': 'stranger', 'isRead': false,
      'image': Blob(Uint8List.fromList([9])), 'savedAt': Timestamp.fromDate(DateTime(2100)),
    });
    expect(await repo.latest('d1'), [2]);
    for (final d in (await box.get()).docs) {
      expect(d.data().containsKey('createdAt'), isFalse);
    }
  });

  testWidgets('a new driver must scan the license, and its photo never reaches the public profile', (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final db = FakeFirebaseFirestore();
    await db.collection('users').doc('d1').set({'fullName': 'Ahmed', 'isDriver': false});
    final photo = img.encodeJpg(tablePhoto());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firestoreProvider.overrideWithValue(db),
        currentUserProvider.overrideWith((ref) => Stream.value(
            const AppUser(uid: 'd1', fullName: 'Ahmed', email: '', phone: '', gender: 'male'))),
        myLicenseProvider.overrideWith((ref) async => null),
        photoPickerProvider.overrideWithValue((_) async => photo),
      ],
      // The app's shell keeps the user loaded; here this Consumer does.
      child: Consumer(builder: (_, ref, _) {
        final user = ref.watch(currentUserProvider).value;
        return MaterialApp(home: user == null ? const SizedBox() : const DriverSetupScreen());
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Driving license number'), findsNothing);
    for (final (i, text) in ['Kia Rio', 'White', '21-1'].indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), text);
    }
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Scan your license to continue.'), findsOneWidget);
    expect((await db.collection('users').doc('d1').get()).data()!['isDriver'], isFalse);

    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.ensureVisible(find.text('Camera'));
    await tester.tap(find.text('Camera'));
    await settle();
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(find.textContaining('We found the card'), findsOneWidget);
    await tester.tap(find.text('Scan'));
    await settle();
    await tester.tap(find.text('Use this scan'));
    await settle();
    expect(find.text('Other users never see this photo.'), findsOneWidget);

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle();
    tester.takeException(); // no router in this test
    final profile = (await db.collection('users').doc('d1').get()).data()!;
    expect(profile['isDriver'], isTrue);
    expect((profile['driver'] as Map).keys, isNot(contains('licenseNumber')));
    expect((profile['driver'] as Map)['hasLicense'], isTrue);
    expect(profile.toString().length, lessThan(600));
    expect((await LicenseRepository(db).latest('d1'))!.length, greaterThan(1000));
  });
}
