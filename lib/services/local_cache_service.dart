import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/academic_models.dart';

class PortalCredentials {
  const PortalCredentials({
    required this.usn,
    required this.password,
  });

  final String usn;
  final String password;

  bool get isComplete => usn.trim().isNotEmpty && password.isNotEmpty;
}

/// Manages local cache (SharedPreferences) and encrypted credentials (FlutterSecureStorage).
class LocalCacheService {
  LocalCacheService({
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const _snapshotKey = 'msrit_go_academic_snapshot_v1';
  static const _lastApiSyncKey = 'msrit_go_last_api_sync_epoch_ms';
  static const _demoModeKey = 'msrit_go_demo_mode_enabled';

  static const _usnKey = 'msrit_go_portal_usn';
  static const _passwordKey = 'msrit_go_portal_password';
  static const _apiTokenKey = 'msrit_go_desktop_bearer_token';

  final FlutterSecureStorage _secureStorage;

  Future<AcademicSnapshot?> loadCachedSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_snapshotKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final snapshot = AcademicSnapshot.fromJson(decoded);
        return AcademicSnapshot(
          courses: snapshot.courses,
          syncedAt: snapshot.syncedAt,
          source: DataSource.cache,
          semesterLabel: snapshot.semesterLabel,
          cgpa: snapshot.cgpa,
        );
      }
    } catch (_) {
      // Ignore corrupt cache and treat as empty.
    }
    return null;
  }

  Future<void> saveSnapshot(AcademicSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_snapshotKey, jsonEncode(snapshot.toJson()));
  }

  Future<void> clearSnapshot() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_snapshotKey);
  }

  Future<DateTime?> loadLastApiSyncTime() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_lastApiSyncKey);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveLastApiSyncTime(DateTime time) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastApiSyncKey, time.millisecondsSinceEpoch);
  }

  Future<bool> loadDemoMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_demoModeKey) ?? false;
  }

  Future<void> saveDemoMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_demoModeKey, enabled);
  }

  Future<PortalCredentials?> loadCredentials() async {
    try {
      final usn = await _secureStorage.read(key: _usnKey);
      final password = await _secureStorage.read(key: _passwordKey);
      if (usn == null || password == null) return null;
      return PortalCredentials(usn: usn, password: password);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCredentials({
    required String usn,
    required String password,
  }) async {
    await _secureStorage.write(key: _usnKey, value: usn.trim().toUpperCase());
    await _secureStorage.write(key: _passwordKey, value: password);
  }

  Future<void> clearCredentials() async {
    await _secureStorage.delete(key: _usnKey);
    await _secureStorage.delete(key: _passwordKey);
  }

  Future<String?> loadDesktopBearerToken() async {
    try {
      final token = await _secureStorage.read(key: _apiTokenKey);
      if (token == null || token.trim().isEmpty) return null;
      return token.trim();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDesktopBearerToken(String token) async {
    final trimmed = token.trim();
    if (trimmed.isEmpty) {
      await _secureStorage.delete(key: _apiTokenKey);
    } else {
      await _secureStorage.write(key: _apiTokenKey, value: trimmed);
    }
  }
}
