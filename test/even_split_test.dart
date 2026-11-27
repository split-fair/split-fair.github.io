import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rent_split/models/app_state.dart';
import 'package:rent_split/models/even_split.dart';
import 'package:rent_split/models/room.dart';
import 'package:rent_split/models/split_result.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('calculateSplit (unchanged math)', () {
    test('shares are score / total score, amounts sum to the rent', () {
      final rooms = mockRooms();
      final r = calculateSplit(rooms: rooms, totalRent: mockRent);
      final scores = rooms.map((x) => x.computeScore()).toList();
      final total = scores.reduce((a, b) => a + b);
      for (var i = 0; i < rooms.length; i++) {
        expect(r[i].percentage, closeTo(scores[i] / total, 1e-12));
        expect(r[i].amount, closeTo(mockRent * scores[i] / total, 1e-9));
      }
      expect(r.fold(0.0, (s, x) => s + x.amount), closeTo(mockRent, 1e-9));
    });

    test('fixture reproduces the mock figures', () {
      final r = calculateSplit(rooms: mockRooms(), totalRent: mockRent);
      expect(r.map((x) => x.amount.round()).toList(), [1284, 1059, 857]);
    });
  });

  group('EvenSplit', () {
    final split = EvenSplit.from(calculateSplit(rooms: mockRooms(), totalRent: mockRent), mockRent);

    test('even share and signed deltas from displayed (rounded) amounts', () {
      expect(split.evenShare, 1067);
      expect(split.people.map((p) => p.delta).toList(), [217, -8, -210]);
      for (final p in split.people) {
        expect(p.amount - split.evenShare, p.delta);
      }
    });

    test('small gaps are neutral, others are more / less', () {
      expect(split.neutralThreshold, 11);
      expect(split.people.map((p) => p.direction).toList(),
          [DeltaDirection.more, DeltaDirection.even, DeltaDirection.less]);
    });

    test('headline subjects and copy', () {
      expect(split.biggestSaver!.name, 'Jo');
      expect(split.biggestPayer!.name, 'Mara');
      expect(split.basicallyEven, isFalse);
      expect(split.shareHeadline, 'Jo pays \$210 less.\nMara pays \$217 more.');
      expect(split.reason, 'Mara covers it — 75 sqft more room than Jo, plus the only private bath.');
    });

    test('identical rooms are "basically even"', () {
      final rooms = [Room(id: 'a', name: 'A', tenant: 'Ann'), Room(id: 'b', name: 'B', tenant: 'Bo')];
      final s = EvenSplit.from(calculateSplit(rooms: rooms, totalRent: 2000), 2000);
      expect(s.basicallyEven, isTrue);
      expect(s.biggestSaver, isNull);
      expect(s.people.every((p) => p.delta == 0), isTrue);
      expect(s.shareHeadline, startsWith('It\'s basically even.'));
    });

    test('empty input is safe', () {
      final s = EvenSplit.from(const [], 0);
      expect(s.count, 0);
      expect(s.basicallyEven, isTrue);
    });

    test('describe() lists size, then features, then feel', () {
      final rooms = mockRooms();
      expect(EvenSplit.describe(rooms[0]), '185 sqft · private bath · quiet');
      expect(EvenSplit.describe(rooms[1]), '150 sqft · balcony · bright');
    });
  });

  group('money formatting', () {
    test('thousands separators and signs', () {
      expect(money(3200), '\$3,200');
      expect(money(1284.4), '\$1,284');
      expect(money(999), '\$999');
      expect(money(1234567), '\$1,234,567');
      expect(signedMoney(217), '+\$217');
      expect(signedMoney(-8), '−\$8');
      expect(signedMoney(0), '\$0');
    });
  });

  group('AppState.previewAmountFor', () {
    // The app ships on iOS; on the test default (Android) the IAP plugin
    // tries to open a Play Billing connection.
    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      SharedPreferences.setMockInitialValues({
        'saved_rooms': Room.encodeList(mockRooms()),
        'saved_rent': mockRent,
      });
    });
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<AppState> loaded() async {
      final s = AppState();
      while (!s.loaded) {
        await Future<void>.delayed(Duration.zero);
      }
      return s;
    }

    test('matches results for the unchanged room and does not mutate state', () async {
      final s = await loaded();
      final before = s.results.map((r) => r.amount).toList();
      final dev = s.rooms[1];
      expect(s.previewAmountFor(dev), closeTo(before[1], 1e-9));

      final withBath = dev.copyWith(hasPrivateBath: true);
      final preview = s.previewAmountFor(withBath)!;
      expect(preview, greaterThan(before[1]));

      // Same as computing the split with the room swapped in.
      final swapped = [s.rooms[0], withBath, s.rooms[2]];
      expect(preview, closeTo(calculateSplit(rooms: swapped, totalRent: mockRent)[1].amount, 1e-9));

      // State untouched.
      expect(s.rooms[1].hasPrivateBath, isFalse);
      expect(s.results.map((r) => r.amount).toList(), before);
    });

    test('unknown room returns null', () async {
      final s = await loaded();
      expect(s.previewAmountFor(Room(id: 'nope', name: 'x', tenant: 'y')), isNull);
    });
  });
}
