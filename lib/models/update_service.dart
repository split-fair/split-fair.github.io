import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Lightweight "a new version is available" prompt.
///
/// iOS updates apps automatically for most people but never tells anyone
/// there's a new version. On launch we ask the public iTunes lookup API for
/// the live App Store version, and if it's newer than the running one we offer
/// Update / Later. Fails silently offline, never blocks, checks at most once
/// a day.
class UpdateService {
  static const bundleId = 'com.splitfair.rentSplit';
  static const appStoreUrl = 'https://apps.apple.com/app/id6761033612';
  static const lastCheckKey = 'update_check_last_iso';

  /// Returns the live App Store version string, or null on any failure.
  final Future<String?> Function() fetchStoreVersion;

  /// The version of the running app (e.g. "1.2.0").
  final Future<String> Function() currentVersion;

  final DateTime Function() now;

  UpdateService({
    Future<String?> Function()? fetchStoreVersion,
    Future<String> Function()? currentVersion,
    DateTime Function()? now,
  })  : fetchStoreVersion = fetchStoreVersion ?? _lookupStoreVersion,
        currentVersion = currentVersion ?? (() async => (await PackageInfo.fromPlatform()).version),
        now = now ?? DateTime.now;

  /// True when [store] is a strictly higher dotted version than [current].
  /// Non-numeric parts count as 0, missing parts as 0 ("1.2" == "1.2.0").
  static bool isNewer(String store, String current) {
    List<int> parts(String v) =>
        v.trim().split('.').map((p) => int.tryParse(RegExp(r'^\d+').stringMatch(p) ?? '') ?? 0).toList();
    final a = parts(store);
    final b = parts(current);
    for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// The newer store version if an update is available and we haven't
  /// checked in the last 24h; otherwise null. Never throws.
  Future<String?> availableUpdate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = DateTime.tryParse(prefs.getString(lastCheckKey) ?? '');
      final t = now();
      if (last != null && t.difference(last) < const Duration(days: 1)) return null;
      await prefs.setString(lastCheckKey, t.toIso8601String());

      final store = await fetchStoreVersion();
      if (store == null) return null;
      final mine = await currentVersion();
      return isNewer(store, mine) ? store : null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _lookupStoreVersion() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.parse('https://itunes.apple.com/lookup?bundleId=$bundleId&country=us');
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 5));
      return parseLookup(body);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Extracts `results[0].version` from an iTunes lookup response.
  static String? parseLookup(String body) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final results = json['results'] as List?;
      if (results == null || results.isEmpty) return null;
      final v = (results.first as Map<String, dynamic>)['version'];
      return v is String && v.isNotEmpty ? v : null;
    } catch (_) {
      return null;
    }
  }

  /// Runs the check and, if there's an update, shows the dialog. Safe to
  /// fire-and-forget from a post-frame callback. iOS only.
  static Future<void> checkAndPrompt(BuildContext context, {UpdateService? service}) async {
    if (service == null && !Platform.isIOS) return;
    final version = await (service ?? UpdateService()).availableUpdate();
    if (version == null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('A new version of Split Fair is available'),
        content: Text('Version $version is out, with a fresh look and every share shown against an even split.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              launchUrl(Uri.parse(appStoreUrl), mode: LaunchMode.externalApplication).catchError((_) => false);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }
}
