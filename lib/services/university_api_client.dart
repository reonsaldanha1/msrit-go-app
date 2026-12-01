import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/academic_models.dart';

class ApiSyncResult {
  const ApiSyncResult({
    required this.success,
    required this.message,
    this.clientConfig,
    this.featureFlags = const [],
    this.cooldownRemainingSeconds = 0,
    this.statusCode,
  });

  final bool success;
  final String message;
  final ClientConfigModel? clientConfig;
  final List<FeatureFlagModel> featureFlags;
  final int cooldownRemainingSeconds;
  final int? statusCode;
}

class ApiPushResult {
  const ApiPushResult({
    required this.success,
    required this.message,
    this.statusCode,
    this.storedCoursesCount = 0,
    this.rejectedReasons = const [],
  });

  final bool success;
  final String message;
  final int? statusCode;
  final int storedCoursesCount;
  final List<String> rejectedReasons;
}

/// Cloudflare-safe client for Better University Public API.
/// Base URL: https://api.university.nawaablabs.com
class UniversityApiClient {
  UniversityApiClient({
    http.Client? httpClient,
    this.baseUrl = 'https://api.university.nawaablabs.com',
    this.cooldown = const Duration(seconds: 60),
    DateTime Function()? nowProvider,
  })  : _httpClient = httpClient ?? http.Client(),
        _now = nowProvider ?? DateTime.now;

  final http.Client _httpClient;
  final String baseUrl;
  final Duration cooldown;
  final DateTime Function() _now;

  DateTime? _lastSyncAt;
  DateTime? _rateLimitedUntil;

  void seedLastSyncAt(DateTime? time) {
    _lastSyncAt = time;
  }

  int remainingCooldownSeconds() {
    final now = _now();
    int remaining = 0;
    if (_lastSyncAt != null) {
      final elapsed = now.difference(_lastSyncAt!);
      if (elapsed < cooldown) {
        remaining = (cooldown - elapsed).inSeconds + 1;
      }
    }
    if (_rateLimitedUntil != null && _rateLimitedUntil!.isAfter(now)) {
      final rlRemaining = _rateLimitedUntil!.difference(now).inSeconds + 1;
      if (rlRemaining > remaining) remaining = rlRemaining;
    }
    return remaining;
  }

  /// Syncs public configuration and feature flags (`GET /api/v1/client-config`
  /// and `GET /api/feature-flags`) while strictly enforcing client-side cooldown.
  Future<ApiSyncResult> syncPublicMetadata({
    String appVersion = '1.0.0',
    int buildNumber = 1,
    bool forceIgnoreCooldown = false,
  }) async {
    if (!forceIgnoreCooldown) {
      final waitSec = remainingCooldownSeconds();
      if (waitSec > 0) {
        return ApiSyncResult(
          success: false,
          message: 'Cooldown active. Wait ${waitSec}s before syncing again.',
          cooldownRemainingSeconds: waitSec,
        );
      }
    }

    _lastSyncAt = _now();

    try {
      final configUri = Uri.parse(
        '$baseUrl/api/v1/client-config?platform=android&version=$appVersion&build=$buildNumber&channel=release',
      );
      final flagsUri = Uri.parse('$baseUrl/api/feature-flags');

      final configResp = await _httpClient.get(
        configUri,
        headers: const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 12));

      if (_isRateLimitOrCloudflareBlock(configResp.statusCode)) {
        return _handleBlockedResponse(configResp);
      }

      ClientConfigModel? config;
      if (configResp.statusCode == 200) {
        final decoded = jsonDecode(configResp.body);
        if (decoded is Map<String, dynamic>) {
          config = ClientConfigModel.fromJson(decoded);
        }
      } else if (configResp.statusCode == 410) {
        return const ApiSyncResult(
          success: false,
          statusCode: 410,
          message: 'API host retired (410). Update app configuration.',
        );
      }

      final flagsResp = await _httpClient.get(
        flagsUri,
        headers: const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 12));

      if (_isRateLimitOrCloudflareBlock(flagsResp.statusCode)) {
        return _handleBlockedResponse(flagsResp, partialConfig: config);
      }

      final flags = <FeatureFlagModel>[];
      if (flagsResp.statusCode == 200) {
        final decoded = jsonDecode(flagsResp.body);
        if (decoded is Map<String, dynamic>) {
          final rawFlags = decoded['flags'] as List<dynamic>? ?? const [];
          for (final item in rawFlags) {
            if (item is Map<String, dynamic>) {
              flags.add(FeatureFlagModel.fromJson(item));
            }
          }
        }
      }

      return ApiSyncResult(
        success: true,
        statusCode: 200,
        message: 'API metadata synced (${config?.status ?? 'ok'}).',
        clientConfig: config,
        featureFlags: flags,
      );
    } catch (e) {
      return ApiSyncResult(
        success: false,
        message: 'Network error during API sync: $e',
      );
    }
  }

  /// Pushes self-reported academics to `POST /api/v1/desktop/academics`.
  /// Requires a valid DesktopSession Bearer token.
  Future<ApiPushResult> pushAcademics({
    required AcademicSnapshot snapshot,
    required String bearerToken,
    String appVersion = '1.0.0',
  }) async {
    final token = bearerToken.trim();
    if (token.isEmpty) {
      return const ApiPushResult(
        success: false,
        message: 'No API bearer token configured. Saved locally only.',
      );
    }

    final payload = snapshot.toDesktopAcademicsPushPayload(
      appVersion: appVersion,
    );
    final encodedBody = jsonEncode(payload);
    // API enforces max 900 KiB (921600 bytes).
    if (utf8.encode(encodedBody).length > 921600) {
      return const ApiPushResult(
        success: false,
        statusCode: 413,
        message: 'Payload exceeds 900 KiB API limit.',
      );
    }

    try {
      final uri = Uri.parse('$baseUrl/api/v1/desktop/academics');
      final response = await _httpClient
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: encodedBody,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final stored = decoded['stored'] as Map<String, dynamic>? ?? const {};
        final courseRecords =
            stored['course_records'] as List<dynamic>? ?? const [];
        final rejected = decoded['rejected'] as List<dynamic>? ?? const [];
        final reasons = rejected
            .whereType<Map<String, dynamic>>()
            .map((r) => '${r['course_code'] ?? r['kind']}: ${r['reason']}')
            .toList();
        return ApiPushResult(
          success: true,
          statusCode: 200,
          storedCoursesCount: courseRecords.length,
          rejectedReasons: reasons,
          message:
              'Pushed to API (${courseRecords.length} course(s) accepted).',
        );
      }

      if (response.statusCode == 429) {
        final retryAfter = _parseRetryAfterSeconds(response);
        _rateLimitedUntil = _now().add(Duration(seconds: retryAfter));
        return ApiPushResult(
          success: false,
          statusCode: 429,
          message: 'API rate limit (429). Retry after ${retryAfter}s.',
        );
      }

      if (response.statusCode == 403) {
        return const ApiPushResult(
          success: false,
          statusCode: 403,
          message: 'Access blocked by Cloudflare/API (403). Saved locally.',
        );
      }

      if (response.statusCode == 401) {
        return const ApiPushResult(
          success: false,
          statusCode: 401,
          message: 'API session expired or invalid (401). Saved locally.',
        );
      }

      if (response.statusCode == 503) {
        return const ApiPushResult(
          success: false,
          statusCode: 503,
          message: 'API push route currently switched off (503). Saved locally.',
        );
      }

      return ApiPushResult(
        success: false,
        statusCode: response.statusCode,
        message: 'API push returned HTTP ${response.statusCode}. Saved locally.',
      );
    } catch (e) {
      return ApiPushResult(
        success: false,
        message: 'API push failed ($e). Saved locally.',
      );
    }
  }

  bool _isRateLimitOrCloudflareBlock(int statusCode) {
    return statusCode == 429 || statusCode == 403;
  }

  ApiSyncResult _handleBlockedResponse(
    http.Response response, {
    ClientConfigModel? partialConfig,
  }) {
    if (response.statusCode == 429) {
      final retryAfter = _parseRetryAfterSeconds(response);
      _rateLimitedUntil = _now().add(Duration(seconds: retryAfter));
      return ApiSyncResult(
        success: false,
        statusCode: 429,
        clientConfig: partialConfig,
        cooldownRemainingSeconds: retryAfter,
        message: 'Rate limited (429). Retry after ${retryAfter}s.',
      );
    }
    return ApiSyncResult(
      success: false,
      statusCode: 403,
      clientConfig: partialConfig,
      message: 'Cloudflare/API returned 403. Using local cached data.',
    );
  }

  int _parseRetryAfterSeconds(http.Response response) {
    final headerVal = response.headers['retry-after'];
    if (headerVal != null) {
      final parsed = int.tryParse(headerVal.trim());
      if (parsed != null && parsed > 0) return parsed;
    }
    try {
      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) {
        final retryAfter = (body['retry_after'] as num?)?.toInt();
        if (retryAfter != null && retryAfter > 0) return retryAfter;
      }
    } catch (_) {}
    return 60;
  }
}
