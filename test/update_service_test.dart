import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rent_split/models/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('isNewer', () {
    test('compares dotted versions numerically', () {
      expect(UpdateService.isNewer('1.2.0', '1.1.10'), isTrue);
      expect(UpdateService.isNewer('1.1.10', '1.1.9'), isTrue);
      expect(UpdateService.isNewer('1.1.10', '1.2.0'), isFalse);
      expect(UpdateService.isNewer('1.2', '1.2.0'), isFalse);
      expect(UpdateService.isNewer('1.2.0', '1.2.0'), isFalse);
      expect(UpdateService.isNewer('2.0', '1.99.99'), isTrue);
    });
  });

  group('parseLookup', () {
    test('reads results[0].version', () {
      expect(UpdateService.parseLookup('{"resultCount":1,"results":[{"version":"1.2.0"}]}'), '1.2.0');
    });
    test('null on empty or junk', () {
      expect(UpdateService.parseLookup('{"resultCount":0,"results":[]}'), isNull);
      expect(UpdateService.parseLookup('<html>'), isNull);
    });
  });

  group('availableUpdate', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));
    final t0 = DateTime(2026, 11, 27, 9);

    UpdateService svc({String? store = '1.3.0', DateTime? at, bool throws = false}) => UpdateService(
          fetchStoreVersion: () async {
            if (throws) throw const SocketExceptionLike();
            return store;
          },
          currentVersion: () async => '1.2.0',
          now: () => at ?? t0,
        );

    test('returns the newer store version', () async {
      expect(await svc().availableUpdate(), '1.3.0');
    });

    test('null when the store is not newer', () async {
      expect(await svc(store: '1.2.0').availableUpdate(), isNull);
    });

    test('offline / errors fail silently', () async {
      expect(await svc(store: null).availableUpdate(), isNull);
      SharedPreferences.setMockInitialValues({});
      expect(await svc(throws: true).availableUpdate(), isNull);
    });

    test('at most once per day', () async {
      expect(await svc().availableUpdate(), '1.3.0');
      expect(await svc(at: t0.add(const Duration(hours: 23))).availableUpdate(), isNull);
      expect(await svc(at: t0.add(const Duration(hours: 25))).availableUpdate(), '1.3.0');
    });
  });

  testWidgets('prompt offers Update and Later; Later dismisses', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final service = UpdateService(
      fetchStoreVersion: () async => '1.3.0',
      currentVersion: () async => '1.2.0',
    );
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) {
        return Scaffold(
          body: TextButton(
            onPressed: () => UpdateService.checkAndPrompt(context, service: service),
            child: const Text('go'),
          ),
        );
      }),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('A new version of Split Fair is available'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('A new version of Split Fair is available'), findsNothing);
  });
}

class SocketExceptionLike implements Exception {
  const SocketExceptionLike();
}
