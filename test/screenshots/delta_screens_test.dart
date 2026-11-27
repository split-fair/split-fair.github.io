// Golden screenshots of the four direction-C screens at iPhone 15 Pro size
// (393×852 pt @3x = 1179×2556 px, same as the mockups).
//
//   flutter test test/screenshots --update-goldens
//
// The PNGs land in test/screenshots/goldens/ and feed the side-by-side sheet
// (tool/side_by_side.py).
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rent_split/models/ad_service.dart';
import 'package:rent_split/models/app_state.dart';
import 'package:rent_split/models/room.dart';
import 'package:rent_split/screens/home_screen.dart';
import 'package:rent_split/screens/results_screen.dart';
import 'package:rent_split/screens/room_edit_screen.dart';
import 'package:rent_split/screens/share_screen.dart';
import 'package:rent_split/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fixtures.dart';

const _size = Size(393, 852);

/// Render as the iPhone build does (Cupertino physics/transitions, StoreKit).
final _ios = TargetPlatformVariant.only(TargetPlatform.iOS);
const _dpr = 3.0;

Future<void> _loadFonts() async {
  final jakarta = FontLoader(AppFonts.family);
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    jakarta.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await jakarta.load();

  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final iconFile = File('$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (iconFile.existsSync()) {
    final icons = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(iconFile.readAsBytesSync().buffer)));
    await icons.load();
  }
}

/// Minimal iOS status bar so the shots read like the mockups.
class _StatusBar extends StatelessWidget {
  const _StatusBar();
  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          height: 54,
          child: Padding(
            padding: EdgeInsets.fromLTRB(30, 0, 26, 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('9:41',
                  style: TextStyle(fontFamily: AppFonts.family, fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink)),
              Spacer(),
              Icon(Icons.signal_cellular_alt_rounded, size: 16, color: AppColors.ink),
              SizedBox(width: 5),
              Icon(Icons.wifi_rounded, size: 16, color: AppColors.ink),
              SizedBox(width: 5),
              Icon(Icons.battery_full_rounded, size: 18, color: AppColors.ink),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({
    'saved_rooms': Room.encodeList(mockRooms()),
    'saved_rent': mockRent,
    'saved_address': mockAddress,
  });
  final s = AppState();
  while (!s.loaded) {
    await Future<void>.delayed(Duration.zero);
  }
  return s;
}

Widget _app(AppState state, Widget home) {
  return ChangeNotifierProvider.value(
    value: state,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) => Stack(children: [child!, const _StatusBar()]),
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    AdService.enabled = false;
    await _loadFonts();
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = _size * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 59 * _dpr, bottom: 34 * _dpr);
    tester.view.viewPadding = const FakeViewPadding(top: 59 * _dpr, bottom: 34 * _dpr);
    addTearDown(tester.view.reset);
  }

  Future<void> shoot(WidgetTester tester, String name) =>
      expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));

  testWidgets('1 home', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    await tester.pumpWidget(_app(state!, const HomeScreen()));
    await tester.pumpAndSettle();
    await shoot(tester, 'c_delta_1_home');
  });

  testWidgets('2 room input', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    // Dev's saved room was a little quieter; dragging "Quiet" down to street
    // noise is what the editor's "since you opened this" chip reports.
    final dev = state!.rooms[1];
    state.updateRoom(dev.id, dev.copyWith(noiseScore: 8));
    await tester.pumpWidget(_app(state, const HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dev'));
    await tester.pumpAndSettle();

    // Set Quiet back to 3 by tapping the slider at 30%.
    final quiet = find.byType(Slider).at(1);
    final r = tester.getRect(quiet);
    await tester.tapAt(Offset(r.left + r.width * 0.3, r.center.dy));
    await tester.pumpAndSettle();
    await shoot(tester, 'c_delta_2_input');
  });

  testWidgets('3 results', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    await tester.pumpWidget(_app(state!, const ResultsScreen()));
    // Play the whole intro timeline (and the deferred review-prompt timer).
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    await shoot(tester, 'c_delta_3_results');
  });

  testWidgets('3b results mid-stretch (t≈1.6s)', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    await tester.pumpWidget(_app(state!, const ResultsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await shoot(tester, 'c_delta_3b_results_motion');
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
  });

  testWidgets('4 share', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    await tester.pumpWidget(_app(state!, ShareScreen(date: DateTime(2026, 12, 1))));
    await tester.pumpAndSettle();
    await shoot(tester, 'c_delta_4_share');
  });

  testWidgets('room editor opens via openRoomEditor and saves', variant: _ios, (tester) async {
    phone(tester);
    final state = await tester.runAsync(_state);
    await tester.pumpWidget(_app(state!, const HomeScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jo'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomEditScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Bigger'));
    await tester.pump();
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(state.rooms[2].sqft, 115);
  });
}
