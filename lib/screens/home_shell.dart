import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/academic_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'attendance_screen.dart';
import 'cie_screen.dart';
import 'portal_webview_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  Future<void> _openPortalRefresh() async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PortalWebViewScreen(controller: widget.controller),
      ),
    );
    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final snapshot = c.snapshot;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Text('MSRIT GO'),
                const SizedBox(width: 8),
                if (c.demoMode)
                  const _HeaderPill(
                    label: 'DEMO',
                    color: AppTheme.statusWarning,
                  )
                else if (snapshot != null)
                  _HeaderPill(
                    label: snapshot.source == DataSource.portal
                        ? 'PORTAL'
                        : 'CACHED',
                    color: AppTheme.accent,
                  ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.icon(
                  onPressed: _openPortalRefresh,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Refresh'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: c.isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    if (snapshot != null || c.statusMessage != null)
                      _SyncInfoStrip(
                        snapshot: snapshot,
                        statusMessage: c.statusMessage,
                      ),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedIndex,
                        children: [
                          AttendanceScreen(
                            controller: c,
                            onRefreshFromPortal: _openPortalRefresh,
                          ),
                          CieScreen(
                            controller: c,
                            onRefreshFromPortal: _openPortalRefresh,
                          ),
                          SettingsScreen(controller: c),
                        ],
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.pie_chart_outline_rounded),
                selectedIcon: Icon(Icons.pie_chart_rounded),
                label: 'Attendance',
              ),
              NavigationDestination(
                icon: Icon(Icons.assessment_outlined),
                selectedIcon: Icon(Icons.assessment_rounded),
                label: 'CIE Marks',
              ),
              NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _SyncInfoStrip extends StatelessWidget {
  const _SyncInfoStrip({
    required this.snapshot,
    required this.statusMessage,
  });

  final AcademicSnapshot? snapshot;
  final String? statusMessage;

  @override
  Widget build(BuildContext context) {
    final syncedText = snapshot != null
        ? 'Updated ${DateFormat('MMM d, h:mm a').format(snapshot!.syncedAt.toLocal())}'
        : statusMessage ?? '';

    if (syncedText.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle, width: 1),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.offline_pin_outlined,
            size: 14,
            color: AppTheme.textMuted,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              syncedText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
