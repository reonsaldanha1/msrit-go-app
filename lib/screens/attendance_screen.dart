import 'package:flutter/material.dart';

import '../models/academic_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class AttendanceScreen extends StatelessWidget {
  const AttendanceScreen({
    super.key,
    required this.controller,
    required this.onRefreshFromPortal,
  });

  final AppController controller;
  final VoidCallback onRefreshFromPortal;

  @override
  Widget build(BuildContext context) {
    final snapshot = controller.snapshot;

    if (snapshot == null || snapshot.courses.isEmpty) {
      return _EmptyAcademicState(
        onRefreshFromPortal: onRefreshFromPortal,
        onEnableDemo: () => controller.setDemoMode(true),
      );
    }

    final overall = snapshot.overallAttendancePercentage;
    final overallColor = AppTheme.statusColorForPercentage(overall);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        _OverallSummaryCard(
          snapshot: snapshot,
          overallPercentage: overall,
          accentColor: overallColor,
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Courses (${snapshot.courses.length})',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
            if (snapshot.criticalCount > 0)
              Text(
                '${snapshot.criticalCount} below 75%',
                style: const TextStyle(
                  color: AppTheme.statusCritical,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ...snapshot.courses.map(
          (course) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CourseAttendanceCard(course: course),
          ),
        ),
      ],
    );
  }
}

class _OverallSummaryCard extends StatelessWidget {
  const _OverallSummaryCard({
    required this.snapshot,
    required this.overallPercentage,
    required this.accentColor,
  });

  final AcademicSnapshot snapshot;
  final double overallPercentage;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OVERALL ATTENDANCE',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${overallPercentage.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.0,
                      ),
                    ),
                  ],
                ),
                _StatusBadge(
                  label: AppTheme.statusLabelForPercentage(overallPercentage),
                  color: accentColor,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (overallPercentage / 100.0).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: AppTheme.surfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${snapshot.totalAttended} / ${snapshot.totalConducted} classes attended',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                  ),
                ),
                if (snapshot.cgpa != null)
                  Text(
                    'CGPA ${snapshot.cgpa!.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: AppTheme.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseAttendanceCard extends StatelessWidget {
  const _CourseAttendanceCard({required this.course});

  final CourseRecord course;

  @override
  Widget build(BuildContext context) {
    final pct = course.attendancePercentage;
    final color = AppTheme.statusColorForPercentage(pct);

    String guidance;
    if (course.totalClasses <= 0) {
      guidance = 'No classes recorded yet';
    } else if (pct < 75.0) {
      final need = course.classesNeededFor75;
      guidance = 'Attend next $need ${need == 1 ? 'class' : 'classes'} for 75%';
    } else if (pct >= 85.0) {
      final miss = course.classesCanMissFor85;
      guidance = miss > 0
          ? 'Can miss $miss ${miss == 1 ? 'class' : 'classes'} (stay >= 85%)'
          : 'On track (>= 85%)';
    } else {
      final miss = course.classesCanMissFor75;
      guidance = miss > 0
          ? 'Can miss $miss ${miss == 1 ? 'class' : 'classes'} (stay >= 75%)'
          : 'Borderline — attend next class';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.courseCode,
                        style: const TextStyle(
                          color: AppTheme.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        course.courseName,
                        style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${pct.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: color,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${course.attendedClasses}/${course.totalClasses}',
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: (pct / 100.0).clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: AppTheme.surfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    guidance,
                    style: TextStyle(
                      color: pct < 75.0
                          ? AppTheme.statusCritical
                          : AppTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                _StatusBadge(
                  label: AppTheme.statusLabelForPercentage(pct),
                  color: color,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _EmptyAcademicState extends StatelessWidget {
  const _EmptyAcademicState({
    required this.onRefreshFromPortal,
    required this.onEnableDemo,
  });

  final VoidCallback onRefreshFromPortal;
  final VoidCallback onEnableDemo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppTheme.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.school_outlined,
                    color: AppTheme.accent,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'No Cached Academics Yet',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'MSRIT GO loads locally cached data first and never scrapes on startup. Sign in via Contineo Portal or explore with Demo Mode.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRefreshFromPortal,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Refresh from Portal'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: onEnableDemo,
                    child: const Text('Load Demo Data'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
