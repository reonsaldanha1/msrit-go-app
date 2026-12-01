import 'dart:math' as math;

enum DataSource { cache, portal, api, demo }

class CieComponent {
  const CieComponent({
    required this.label,
    required this.scored,
    required this.maxMarks,
  });

  final String label;
  final double scored;
  final double maxMarks;

  double get percentage => maxMarks > 0 ? (scored / maxMarks) * 100.0 : 0.0;

  Map<String, dynamic> toJson() => {
        'label': label,
        'scored': scored,
        'max_marks': maxMarks,
      };

  factory CieComponent.fromJson(Map<String, dynamic> json) {
    return CieComponent(
      label: (json['label'] as String? ?? 'CIE').trim(),
      scored: (json['scored'] as num?)?.toDouble() ?? 0.0,
      maxMarks: (json['max_marks'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CourseRecord {
  const CourseRecord({
    required this.courseCode,
    required this.courseName,
    required this.attendedClasses,
    required this.totalClasses,
    this.cieComponents = const [],
    this.cieTotal,
    this.cieMax,
  });

  final String courseCode;
  final String courseName;
  final int attendedClasses;
  final int totalClasses;
  final List<CieComponent> cieComponents;
  final double? cieTotal;
  final double? cieMax;

  double get attendancePercentage {
    if (totalClasses <= 0) return 0.0;
    return (attendedClasses / totalClasses) * 100.0;
  }

  /// Number of consecutive classes the student must attend to reach >= 75%.
  int get classesNeededFor75 {
    if (totalClasses <= 0 || attendancePercentage >= 75.0) return 0;
    // (attended + x) / (total + x) >= 0.75 => x >= 3*total - 4*attended
    return math.max(0, 3 * totalClasses - 4 * attendedClasses);
  }

  /// Number of upcoming classes the student can miss while staying >= 75%.
  int get classesCanMissFor75 {
    if (totalClasses <= 0 || attendancePercentage < 75.0) return 0;
    // attended / (total + x) >= 0.75 => x <= (4*attended - 3*total) / 3
    return math.max(0, ((4 * attendedClasses - 3 * totalClasses) / 3).floor());
  }

  /// Number of upcoming classes the student can miss while staying >= 85%.
  int get classesCanMissFor85 {
    if (totalClasses <= 0 || attendancePercentage < 85.0) return 0;
    // attended / (total + x) >= 0.85 => x <= (attended / 0.85) - total
    return math.max(0, ((attendedClasses / 0.85) - totalClasses).floor());
  }

  double get computedCieTotal {
    if (cieTotal != null) return cieTotal!;
    return cieComponents.fold<double>(0.0, (sum, item) => sum + item.scored);
  }

  double get computedCieMax {
    if (cieMax != null) return cieMax!;
    return cieComponents.fold<double>(0.0, (sum, item) => sum + item.maxMarks);
  }

  Map<String, dynamic> toJson() => {
        'course_code': courseCode,
        'course_name': courseName,
        'attended_classes': attendedClasses,
        'total_classes': totalClasses,
        'cie_components': cieComponents.map((e) => e.toJson()).toList(),
        if (cieTotal != null) 'cie_total': cieTotal,
        if (cieMax != null) 'cie_max': cieMax,
      };

  factory CourseRecord.fromJson(Map<String, dynamic> json) {
    final rawCie = json['cie_components'] as List<dynamic>? ?? const [];
    return CourseRecord(
      courseCode: (json['course_code'] as String? ?? 'UNKNOWN').trim(),
      courseName: (json['course_name'] as String? ?? 'Course').trim(),
      attendedClasses: (json['attended_classes'] as num?)?.toInt() ?? 0,
      totalClasses: (json['total_classes'] as num?)?.toInt() ?? 0,
      cieComponents: rawCie
          .whereType<Map<String, dynamic>>()
          .map(CieComponent.fromJson)
          .toList(),
      cieTotal: (json['cie_total'] as num?)?.toDouble(),
      cieMax: (json['cie_max'] as num?)?.toDouble(),
    );
  }
}

class AcademicSnapshot {
  const AcademicSnapshot({
    required this.courses,
    required this.syncedAt,
    required this.source,
    this.semesterLabel,
    this.cgpa,
  });

  final List<CourseRecord> courses;
  final DateTime syncedAt;
  final DataSource source;
  final String? semesterLabel;
  final double? cgpa;

  double get overallAttendancePercentage {
    final total = courses.fold<int>(0, (s, c) => s + c.totalClasses);
    if (total <= 0) return 0.0;
    final attended = courses.fold<int>(0, (s, c) => s + c.attendedClasses);
    return (attended / total) * 100.0;
  }

  int get totalAttended =>
      courses.fold<int>(0, (s, c) => s + c.attendedClasses);

  int get totalConducted => courses.fold<int>(0, (s, c) => s + c.totalClasses);

  int get criticalCount =>
      courses.where((c) => c.attendancePercentage < 75.0).length;

  /// Builds a sanitized payload for `POST /api/v1/desktop/academics`.
  /// Strictly excludes all identity fields (USN, name, email, mobile, dob, photo).
  Map<String, dynamic> toDesktopAcademicsPushPayload({
    required String appVersion,
  }) {
    return {
      'schema_version': 1,
      'scraped_at': syncedAt.toUtc().toIso8601String(),
      'client': {
        'app_version': appVersion,
        'platform': 'linux',
        'library_version': appVersion,
      },
      'academics': {
        'courses': courses
            .map(
              (c) => {
                'course_code': c.courseCode,
                'course_name': c.courseName,
                'attendance': {
                  'attended': c.attendedClasses,
                  'total': c.totalClasses,
                  'percentage': double.parse(
                    c.attendancePercentage.toStringAsFixed(2),
                  ),
                },
                'cie': {
                  'total': c.computedCieTotal,
                  'max': c.computedCieMax,
                  'components': c.cieComponents.map((e) => e.toJson()).toList(),
                },
              },
            )
            .toList(),
      },
    };
  }

  Map<String, dynamic> toJson() => {
        'courses': courses.map((e) => e.toJson()).toList(),
        'synced_at': syncedAt.toIso8601String(),
        'source': source.name,
        if (semesterLabel != null) 'semester_label': semesterLabel,
        if (cgpa != null) 'cgpa': cgpa,
      };

  factory AcademicSnapshot.fromJson(Map<String, dynamic> json) {
    final rawCourses = json['courses'] as List<dynamic>? ?? const [];
    final sourceStr = json['source'] as String? ?? 'cache';
    final parsedSource = DataSource.values.firstWhere(
      (s) => s.name == sourceStr,
      orElse: () => DataSource.cache,
    );
    return AcademicSnapshot(
      courses: rawCourses
          .whereType<Map<String, dynamic>>()
          .map(CourseRecord.fromJson)
          .toList(),
      syncedAt: DateTime.tryParse(json['synced_at'] as String? ?? '') ??
          DateTime.now(),
      source: parsedSource,
      semesterLabel: json['semester_label'] as String?,
      cgpa: (json['cgpa'] as num?)?.toDouble(),
    );
  }
}

class ClientConfigModel {
  const ClientConfigModel({
    required this.status,
    required this.latestVersion,
    required this.minimumSupportedBuild,
    this.updateUrl,
    this.releaseNotes,
  });

  final String status;
  final String latestVersion;
  final int minimumSupportedBuild;
  final String? updateUrl;
  final String? releaseNotes;

  factory ClientConfigModel.fromJson(Map<String, dynamic> json) {
    return ClientConfigModel(
      status: json['status'] as String? ?? 'current',
      latestVersion: json['latestVersion'] as String? ?? '1.0.0',
      minimumSupportedBuild:
          (json['minimumSupportedBuild'] as num?)?.toInt() ?? 0,
      updateUrl: json['updateUrl'] as String?,
      releaseNotes: json['releaseNotes'] as String?,
    );
  }
}

class FeatureFlagModel {
  const FeatureFlagModel({
    required this.key,
    required this.enabled,
    this.note,
  });

  final String key;
  final bool enabled;
  final String? note;

  factory FeatureFlagModel.fromJson(Map<String, dynamic> json) {
    return FeatureFlagModel(
      key: json['key'] as String? ?? '',
      enabled: json['enabled'] as bool? ?? true,
      note: json['note'] as String?,
    );
  }
}
