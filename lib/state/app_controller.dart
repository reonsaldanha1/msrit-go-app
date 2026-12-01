import 'package:flutter/foundation.dart';

import '../models/academic_models.dart';
import '../services/local_cache_service.dart';
import '../services/mock_data.dart';
import '../services/university_api_client.dart';

/// Coordinates cache-first loading, cooldown-guarded API syncs,
/// Contineo portal updates, and demo mode.
class AppController extends ChangeNotifier {
  AppController({
    LocalCacheService? cacheService,
    UniversityApiClient? apiClient,
  })  : _cache = cacheService ?? LocalCacheService(),
        _api = apiClient ?? UniversityApiClient();

  final LocalCacheService _cache;
  final UniversityApiClient _api;

  AcademicSnapshot? _snapshot;
  PortalCredentials? _credentials;
  String? _desktopBearerToken;
  ClientConfigModel? _clientConfig;
  List<FeatureFlagModel> _featureFlags = const [];

  bool _isLoading = true;
  bool _isSyncingApi = false;
  bool _demoMode = false;
  String? _statusMessage;

  AcademicSnapshot? get snapshot => _snapshot;
  PortalCredentials? get credentials => _credentials;
  bool get hasCredentials => _credentials?.isComplete ?? false;
  bool get hasApiToken =>
      _desktopBearerToken != null && _desktopBearerToken!.isNotEmpty;
  String? get desktopBearerToken => _desktopBearerToken;
  ClientConfigModel? get clientConfig => _clientConfig;
  List<FeatureFlagModel> get featureFlags => _featureFlags;

  bool get isLoading => _isLoading;
  bool get isSyncingApi => _isSyncingApi;
  bool get demoMode => _demoMode;
  String? get statusMessage => _statusMessage;

  int get cooldownRemainingSeconds => _api.remainingCooldownSeconds();

  /// Cache-first startup: loads local snapshot immediately, never scrapes on
  /// startup, and optionally performs a single cooldown-guarded API metadata sync.
  Future<void> initialize({bool syncApiOnStart = true}) async {
    _isLoading = true;
    notifyListeners();

    _demoMode = await _cache.loadDemoMode();
    _credentials = await _cache.loadCredentials();
    _desktopBearerToken = await _cache.loadDesktopBearerToken();
    final lastSync = await _cache.loadLastApiSyncTime();
    _api.seedLastSyncAt(lastSync);

    if (_demoMode) {
      _snapshot = MockData.createDemoSnapshot();
    } else {
      _snapshot = await _cache.loadCachedSnapshot();
    }

    _isLoading = false;
    notifyListeners();

    if (syncApiOnStart && !_demoMode) {
      await syncPublicApiMetadata();
    }
  }

  Future<void> setDemoMode(bool enabled) async {
    _demoMode = enabled;
    await _cache.saveDemoMode(enabled);
    if (enabled) {
      _snapshot = MockData.createDemoSnapshot();
      _statusMessage = 'Demo mode enabled with sample MSRIT data.';
    } else {
      _snapshot = await _cache.loadCachedSnapshot();
      _statusMessage = _snapshot == null
          ? 'Demo mode disabled. Tap "Refresh from Portal" to load your data.'
          : 'Loaded cached academic data.';
    }
    notifyListeners();
  }

  Future<void> saveCredentials({
    required String usn,
    required String password,
  }) async {
    await _cache.saveCredentials(usn: usn, password: password);
    _credentials = PortalCredentials(
      usn: usn.trim().toUpperCase(),
      password: password,
    );
    _statusMessage = 'Contineo credentials saved securely.';
    notifyListeners();
  }

  Future<void> clearCredentials() async {
    await _cache.clearCredentials();
    _credentials = null;
    _statusMessage = 'Saved credentials removed.';
    notifyListeners();
  }

  Future<void> saveDesktopBearerToken(String token) async {
    await _cache.saveDesktopBearerToken(token);
    _desktopBearerToken = token.trim().isEmpty ? null : token.trim();
    _statusMessage = _desktopBearerToken == null
        ? 'API session token cleared.'
        : 'API session token saved securely.';
    notifyListeners();
  }

  Future<void> clearCachedAcademics() async {
    await _cache.clearSnapshot();
    if (!_demoMode) {
      _snapshot = null;
    }
    _statusMessage = 'Local academic cache cleared.';
    notifyListeners();
  }

  /// Calls public API metadata endpoints (`client-config` and `feature-flags`)
  /// respecting the 60s client-side cooldown and Cloudflare 429/403 responses.
  Future<ApiSyncResult> syncPublicApiMetadata() async {
    _isSyncingApi = true;
    notifyListeners();

    final result = await _api.syncPublicMetadata();
    if (result.clientConfig != null) {
      _clientConfig = result.clientConfig;
    }
    if (result.featureFlags.isNotEmpty) {
      _featureFlags = result.featureFlags;
    }
    if (result.success) {
      await _cache.saveLastApiSyncTime(DateTime.now());
    }
    _statusMessage = result.message;

    _isSyncingApi = false;
    notifyListeners();
    return result;
  }

  /// Saves newly scraped portal courses to local cache and pushes sanitized
  /// JSON to `POST /api/v1/desktop/academics` if a Bearer token is configured.
  Future<String> applyPortalExtraction(List<CourseRecord> courses) async {
    final newSnapshot = AcademicSnapshot(
      courses: courses,
      syncedAt: DateTime.now(),
      source: DataSource.portal,
      semesterLabel: _snapshot?.semesterLabel,
      cgpa: _snapshot?.cgpa,
    );

    _demoMode = false;
    await _cache.saveDemoMode(false);
    await _cache.saveSnapshot(newSnapshot);
    _snapshot = newSnapshot;

    final token = _desktopBearerToken;
    if (token == null || token.isEmpty) {
      _statusMessage =
          'Synced ${courses.length} course(s) from Contineo (saved locally).';
      notifyListeners();
      return _statusMessage!;
    }

    final pushResult = await _api.pushAcademics(
      snapshot: newSnapshot,
      bearerToken: token,
    );
    _statusMessage =
        'Synced ${courses.length} course(s). ${pushResult.message}';
    notifyListeners();
    return _statusMessage!;
  }
}
