import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/academic_models.dart';
import '../services/portal_scraper_js.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class PortalWebViewScreen extends StatefulWidget {
  const PortalWebViewScreen({
    super.key,
    required this.controller,
  });

  final AppController controller;

  @override
  State<PortalWebViewScreen> createState() => _PortalWebViewScreenState();
}

class _PortalWebViewScreenState extends State<PortalWebViewScreen> {
  late final WebViewController _webViewController;
  bool _isPageLoading = true;
  bool _isExtracting = false;
  String _statusBanner = 'Enter the Security code (CAPTCHA) and sign in.';

  @override
  void initState() {
    super.initState();
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppTheme.background)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) {
              setState(() => _isPageLoading = true);
            }
          },
          onPageFinished: (_) async {
            if (mounted) {
              setState(() => _isPageLoading = false);
            }
            await _handlePageFinished();
          },
          onWebResourceError: (error) {
            if (mounted) {
              setState(() {
                _isPageLoading = false;
                _statusBanner = 'Portal load issue: ${error.description}';
              });
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(PortalScraperJs.portalUrl));
  }

  Future<void> _handlePageFinished() async {
    if (_isExtracting) return;

    // 1. Auto-fill saved USN & password if present on login form.
    final creds = widget.controller.credentials;
    if (creds != null && creds.isComplete) {
      final autoFillJs = PortalScraperJs.buildAutoFillScript(
        usn: creds.usn,
        password: creds.password,
      );
      await _webViewController.runJavaScriptReturningResult(autoFillJs);
    }

    // 2. Check if we reached the authenticated dashboard and extract tables.
    await _tryExtractDashboard(silentIfNotReady: true);
  }

  Future<void> _tryExtractDashboard({required bool silentIfNotReady}) async {
    if (_isExtracting) return;
    _isExtracting = true;

    try {
      final rawResult = await _webViewController.runJavaScriptReturningResult(
        PortalScraperJs.extractDashboardScript,
      );
      final normalized = _unwrapJsJson(rawResult);
      if (normalized == null) {
        if (!silentIfNotReady && mounted) {
          setState(() => _statusBanner = 'Could not read portal DOM yet.');
        }
        return;
      }

      final decoded = jsonDecode(normalized);
      if (decoded is! Map<String, dynamic>) return;

      final isDashboard = decoded['isDashboard'] == true;
      final rawCourses = decoded['courses'] as List<dynamic>? ?? const [];

      if (!isDashboard || rawCourses.isEmpty) {
        if (!silentIfNotReady && mounted) {
          setState(() {
            _statusBanner =
                'No attendance/CIE tables detected yet. Navigate to your dashboard and tap Extract.';
          });
        }
        return;
      }

      final courses = rawCourses
          .whereType<Map<String, dynamic>>()
          .map(CourseRecord.fromJson)
          .toList();

      if (courses.isEmpty) return;

      final summary = await widget.controller.applyPortalExtraction(courses);
      if (!mounted) return;
      Navigator.of(context).pop(summary);
    } catch (_) {
      if (!silentIfNotReady && mounted) {
        setState(() {
          _statusBanner = 'Extraction failed. Ensure tables are visible.';
        });
      }
    } finally {
      _isExtracting = false;
    }
  }

  String? _unwrapJsJson(Object? raw) {
    if (raw == null) return null;
    var text = raw.toString().trim();
    if (text.isEmpty || text == 'null') return null;
    // Android WebView wraps string results in quotes and escapes inner quotes.
    if (text.startsWith('"') && text.endsWith('"')) {
      try {
        final unescaped = jsonDecode(text);
        if (unescaped is String) return unescaped;
      } catch (_) {}
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contineo Portal'),
        actions: [
          TextButton.icon(
            onPressed: () => _tryExtractDashboard(silentIfNotReady: false),
            icon: const Icon(Icons.download_done_rounded, size: 18),
            label: const Text('Extract'),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppTheme.surfaceCard,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  widget.controller.hasCredentials
                      ? Icons.key_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: AppTheme.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.controller.hasCredentials
                        ? _statusBanner
                        : 'Tip: Save USN & password in Settings for auto-fill.',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isPageLoading)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppTheme.accent,
              backgroundColor: AppTheme.surfaceElevated,
            ),
          Expanded(
            child: WebViewWidget(controller: _webViewController),
          ),
        ],
      ),
    );
  }
}
