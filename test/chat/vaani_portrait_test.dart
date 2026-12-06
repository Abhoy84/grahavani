import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grahavani/data/db/local_store.dart';
import 'package:grahavani/data/providers.dart';
import 'package:grahavani/features/call/call_controller.dart';
import 'package:grahavani/features/call/guru_avatar.dart';
import 'package:grahavani/features/call/vaani_portrait.dart';

void main() {
  group('VaaniAssets.from', () {
    test('needs the calm clip and the mouth shapes for video', () {
      expect(VaaniAssets.from([VaaniAssets.idle]).video, isFalse);
      final a = VaaniAssets.from([VaaniAssets.idle, VaaniAssets.mouths, 'assets/data/cities.tsv']);
      expect(a.video, isTrue);
      expect(a.photo, isNull);
      expect(a.any, isTrue);
    });

    test('finds a still photo', () {
      final a = VaaniAssets.from(['assets/vaani/portrait.png', 'assets/vaani/README.md']);
      expect(a.video, isFalse);
      expect(a.photo, 'assets/vaani/portrait.png');
      expect(a.any, isTrue);
    });

    test('nothing realistic', () {
      expect(VaaniAssets.from(['assets/vaani/README.md']).any, isFalse);
    });
  });

  test('mouth shapes and head movement load from JSON', () {
    final set = MouthSet.fromJson({
      'fps': 24,
      'size': 640,
      'box': [240, 306, 176, 112],
      'levels': [
        {
          'open': 0,
          'files': ['m0a.png', 'm0b.png'],
        },
        {
          'open': 0.3,
          'files': ['m1a.png'],
        },
      ],
      'idle': [
        [1, 0, 0, 0, 1, 0],
        [0.99, -0.02, 5, 0.02, 0.99, -3],
      ],
    });
    expect(set.levels, [
      ['assets/vaani/mouth/m0a.png', 'assets/vaani/mouth/m0b.png'],
      ['assets/vaani/mouth/m1a.png'],
    ]);
    expect(set.box, const Rect.fromLTWH(240, 306, 176, 112));
    // Column-major 4x4: a, c in the first column; tx, ty in the last.
    expect(set.matrixAt(1), [0.99, 0.02, 0, 0, -0.02, 0.99, 0, 0, 0, 0, 1, 0, 5, -3, 0, 1]);
    expect(set.matrixAt(2), set.matrixAt(0), reason: 'the clip loops');
  });

  group('MouthDriver', () {
    const dt = 1 / 60;
    void run(MouthDriver d, double loudness, double seconds) {
      for (var t = 0.0; t < seconds; t += dt) {
        d.update(loudness, dt);
      }
    }

    test('silence keeps her own closed mouth', () {
      final d = MouthDriver(8);
      run(d, 0, 1);
      expect(d.level, -1);
    });

    test('opens with the voice and closes in a pause', () {
      final d = MouthDriver(8);
      run(d, 0.15, 0.2);
      expect(d.level, 7);
      run(d, 0.06, 0.3);
      expect(d.level, inInclusiveRange(1, 5));
      run(d, 0, 0.3);
      expect(d.level, -1);
    });

    test('works the same for a quiet voice', () {
      final d = MouthDriver(8);
      run(d, 0.01, 0.2);
      expect(d.level, 7);
    });

    test('a new syllable picks another shape of the level', () {
      final d = MouthDriver(8);
      run(d, 0.15, 0.2);
      final first = d.variant;
      run(d, 0, 0.3);
      run(d, 0.15, 0.2);
      expect(d.variant, isNot(first));
    });

    test('a shape is held at least a moment', () {
      final d = MouthDriver(8);
      run(d, 0.15, 0.2);
      var changes = 0;
      var last = d.level;
      for (var i = 0; i < 60; i++) {
        d.update(i.isEven ? 0.15 : 0, dt);
        if (d.level != last) changes++;
        last = d.level;
      }
      expect(changes, lessThanOrEqualTo(15), reason: 'at most one change per 70 ms');
    });
  });

  test('the look is remembered', () async {
    final store = await LocalStore.inMemory();
    final c = ProviderContainer(overrides: [localStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    expect(c.read(vaaniLookProvider), VaaniLook.illustrated, reason: 'illustrated by default');
    await c.read(vaaniLookProvider.notifier).set(VaaniLook.realistic);
    expect(store.getSetting<String>(SettingKeys.vaaniLook), 'realistic');

    final again = ProviderContainer(overrides: [localStoreProvider.overrideWithValue(store)]);
    addTearDown(again.dispose);
    expect(again.read(vaaniLookProvider), VaaniLook.realistic);
  });

  testWidgets('a portrait replaces the drawing inside the ring', (tester) async {
    const face = Key('face');
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            height: 300,
            child: GuruAvatar(
              phase: CallPhase.listening,
              animate: false,
              portrait: (_) => const ColoredBox(key: face, color: Colors.pink),
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byKey(face));
    // A circle of radius 0.36 at (0.5, 0.42) of the 300 px square.
    expect(box.width, closeTo(216, 1));
    expect(box.center.dx, closeTo(150, 1));
    expect(box.center.dy, closeTo(126, 1));
    expect(find.byType(ClipOval), findsOneWidget);
  });

  testWidgets('without files the portrait asks for the drawing back', (tester) async {
    var failed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: VaaniPortrait(assets: const VaaniAssets(), onFailed: () => failed = true),
      ),
    );
    await tester.pump();
    expect(failed, isTrue);
  });
}
