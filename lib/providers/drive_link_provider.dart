import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_type.dart';

/// Maps a local-only file id ("docs::s_min_1") to the Drive file id that backs
/// it up. Persisted via shared_preferences so the link survives restarts.
class DriveLinkNotifier extends StateNotifier<Map<String, String>> {
  DriveLinkNotifier() : super(const {}) {
    _bootstrap();
  }

  static const _prefsKey = 'drive_link_map_v1';

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        state = decoded.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
      }
    } catch (_) {
      // ignore bad JSON; we'll rebuild on next backup
    }
  }

  Future<void> _persist(Map<String, String> next) async {
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(next));
    } catch (_) {}
  }

  String _key(AppType type, String localId) => '${type.name}::$localId';

  String? driveIdFor(AppType type, String localId) =>
      state[_key(type, localId)];

  Future<void> link({
    required AppType type,
    required String localId,
    required String driveId,
  }) async {
    final next = {...state, _key(type, localId): driveId};
    await _persist(next);
  }

  Future<void> unlink({required AppType type, required String localId}) async {
    final next = {...state}..remove(_key(type, localId));
    await _persist(next);
  }
}

final driveLinkProvider =
    StateNotifierProvider<DriveLinkNotifier, Map<String, String>>(
      (ref) => DriveLinkNotifier(),
    );
