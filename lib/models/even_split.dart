import 'dart:math' as math;

import 'room.dart';
import 'split_result.dart';

/// Which way a person's fair share moves relative to an even split.
enum DeltaDirection { more, less, even }

/// One person's fair share, stated against the even split.
///
/// Amounts are whole dollars as displayed. The delta is computed from the
/// rounded figures (`amount - evenShare`) so the numbers on screen always add
/// up: $1,284 − $1,067 reads as +$217, never +$218.
class PersonDelta {
  final int index;
  final SplitResult result;
  final int amount;
  final int delta;
  final DeltaDirection direction;

  const PersonDelta({
    required this.index,
    required this.result,
    required this.amount,
    required this.delta,
    required this.direction,
  });

  Room get room => result.room;
  String get name => room.tenant.trim().isEmpty ? room.name : room.tenant.trim();
  int get absDelta => delta.abs();
}

/// The even-split framing of direction C, derived purely from the existing
/// [calculateSplit] output. It never changes what anyone pays — it only
/// re-states each share relative to `total / n`.
class EvenSplit {
  final double total;
  final int evenShare;
  final List<PersonDelta> people;

  /// Deltas at or below this many dollars read as "basically even" and get
  /// the neutral grey chip instead of green / coral.
  final int neutralThreshold;

  const EvenSplit._(this.total, this.evenShare, this.people, this.neutralThreshold);

  factory EvenSplit.from(List<SplitResult> results, double total) {
    if (results.isEmpty) return EvenSplit._(total, 0, const [], 0);
    final even = (total / results.length).round();
    final threshold = neutralThresholdFor(even);
    final people = <PersonDelta>[];
    for (var i = 0; i < results.length; i++) {
      final amount = results[i].amount.round();
      final delta = amount - even;
      final dir = delta.abs() <= threshold
          ? DeltaDirection.even
          : (delta > 0 ? DeltaDirection.more : DeltaDirection.less);
      people.add(PersonDelta(index: i, result: results[i], amount: amount, delta: delta, direction: dir));
    }
    return EvenSplit._(total, even, people, threshold);
  }

  /// `max($5, 1% of the even share)`.
  static int neutralThresholdFor(int evenShare) => math.max(5, (evenShare * 0.01).round());

  int get count => people.length;

  /// The person who saves the most versus an even split, if anyone does.
  PersonDelta? get biggestSaver {
    PersonDelta? best;
    for (final p in people) {
      if (p.direction != DeltaDirection.less) continue;
      if (best == null || p.delta < best.delta) best = p;
    }
    return best;
  }

  /// The person who pays the most above an even split, if anyone does.
  PersonDelta? get biggestPayer {
    PersonDelta? best;
    for (final p in people) {
      if (p.direction != DeltaDirection.more) continue;
      if (best == null || p.delta > best.delta) best = p;
    }
    return best;
  }

  /// True when every share is within [neutralThreshold] of even — the
  /// "this one's basically even" state the README calls for.
  bool get basicallyEven => biggestSaver == null && biggestPayer == null;

  /// Largest absolute gap from even, in dollars.
  int get maxGap => people.fold(0, (m, p) => math.max(m, p.absDelta));

  /// One-line explanation under the results headline.
  String get reason {
    if (basicallyEven) {
      return 'Every room lands within ${money(maxGap)} of ${money(evenShare)}, so the rooms are close to equal.';
    }
    final payer = biggestPayer;
    final saver = biggestSaver;
    if (payer == null) {
      return '${saver!.name}\'s room scores lowest on size, features and feel.';
    }
    final covers = (saver == null || payer.absDelta >= saver.absDelta) ? 'covers it' : 'covers most of it';
    final bits = <String>[];
    if (saver != null) {
      final diff = (payer.room.sqft - saver.room.sqft).round();
      if (diff > 0) bits.add('$diff sqft more room than ${saver.name}');
    }
    final unique = uniqueFeatures(payer.room, people.map((p) => p.room).toList());
    if (unique.isNotEmpty) bits.add('the only ${unique.first}');
    if (bits.isEmpty) return '${payer.name} $covers — that room scores highest on size, features and feel.';
    final joined = bits.length == 1 ? bits.first : '${bits[0]}, plus ${bits[1]}';
    return '${payer.name} $covers — $joined.';
  }

  /// "Jo pays $210 less. Mara pays $217 more." — the share-card headline.
  String get shareHeadline {
    if (basicallyEven) return 'It\'s basically even.\nNo one is more than ${money(maxGap)} off.';
    final lines = <String>[];
    final saver = biggestSaver;
    final payer = biggestPayer;
    if (saver != null) lines.add('${saver.name} pays ${money(saver.absDelta)} less.');
    if (payer != null) lines.add('${payer.name} pays ${money(payer.absDelta)} more.');
    return lines.join('\n');
  }

  /// Features this room has that no other room in the split has, in the
  /// app's scoring order (biggest point value first).
  static List<String> uniqueFeatures(Room room, List<Room> all) {
    final others = all.where((r) => r.id != room.id).toList();
    final out = <String>[];
    void check(bool has, bool Function(Room) otherHas, String label) {
      if (has && !others.any(otherHas)) out.add(label);
    }

    check(room.hasPrivateBath, (r) => r.hasPrivateBath, 'private bath');
    check(room.hasParking, (r) => r.hasParking, 'parking spot');
    check(room.hasBalcony, (r) => r.hasBalcony, 'balcony');
    check(room.hasWalkInCloset, (r) => r.hasWalkInCloset, 'walk-in closet');
    check(room.hasAC, (r) => r.hasAC, 'A/C');
    return out;
  }

  /// Short descriptors for a person card: "185 sqft · private bath · quiet".
  static String describe(Room room, {int maxBits = 2}) {
    final bits = <String>['${room.sqft.round()} sqft'];
    final feats = <String>[
      if (room.hasPrivateBath) 'private bath',
      if (room.hasParking) 'parking',
      if (room.hasBalcony) 'balcony',
      if (room.hasWalkInCloset) 'walk-in closet',
      if (room.hasAC) 'A/C',
      ...room.customFeatures.where((f) => f.enabled).map((f) => f.name),
    ];
    // Upsides first, then downsides.
    final feel = <String>[
      if (room.noiseScore >= 7) 'quiet',
      if (room.naturalLightScore >= 7) 'bright',
      if (room.storageScore >= 8) 'lots of storage',
      if (room.noiseScore <= 3) 'street noise',
      if (room.naturalLightScore <= 3) 'dim',
      if (room.storageScore <= 2) 'little storage',
    ];
    for (final b in [...feats, ...feel]) {
      if (bits.length > maxBits) break;
      bits.add(b);
    }
    return bits.join(' · ');
  }
}

/// `$1,284` — whole dollars with thousands separators.
String money(num value) {
  final v = value.round();
  final neg = v < 0;
  final s = v.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${neg ? '−' : ''}\$$buf';
}

/// `+$217` / `−$8` / `$0` — a signed delta chip label (true minus sign).
String signedMoney(int delta) {
  if (delta > 0) return '+${money(delta)}';
  if (delta < 0) return '−${money(-delta)}';
  return money(0);
}
