import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:msrit_go/services/university_api_client.dart';

void main() {
  group('UniversityApiClient', () {
    test('enforces 60-second client-side cooldown between syncs', () async {
      var now = DateTime.utc(2026, 12, 1, 12, 0, 0);
      var callCount = 0;

      final mockHttp = MockClient((request) async {
        callCount++;
        if (request.url.path == '/api/v1/client-config') {
          return http.Response(
            jsonEncode({
              'platform': 'android',
              'currentVersion': '1.0.0',
              'currentBuild': 1,
              'latestVersion': '1.0.0',
              'latestBuild': 1,
              'minimumSupportedBuild': 1,
              'status': 'current',
              'updateUrl': 'https://example.com',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'flags': []}), 200);
      });

      final client = UniversityApiClient(
        httpClient: mockHttp,
        nowProvider: () => now,
      );

      final first = await client.syncPublicMetadata();
      expect(first.success, isTrue);
      expect(callCount, 2);

      // Immediate second call should be blocked by client-side cooldown.
      now = now.add(const Duration(seconds: 20));
      final second = await client.syncPublicMetadata();
      expect(second.success, isFalse);
      expect(second.cooldownRemainingSeconds, greaterThan(0));
      expect(callCount, 2);
    });

    test('handles 429 Retry-After gracefully', () async {
      final mockHttp = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'rate_limited', 'retry_after': 120}),
          429,
          headers: {'retry-after': '120'},
        );
      });

      final client = UniversityApiClient(httpClient: mockHttp);
      final result = await client.syncPublicMetadata();
      expect(result.success, isFalse);
      expect(result.statusCode, 429);
      expect(result.cooldownRemainingSeconds, 120);
    });

    test('handles 403 Cloudflare block gracefully', () async {
      final mockHttp = MockClient((request) async {
        return http.Response('Forbidden', 403);
      });

      final client = UniversityApiClient(httpClient: mockHttp);
      final result = await client.syncPublicMetadata();
      expect(result.success, isFalse);
      expect(result.statusCode, 403);
    });
  });
}
