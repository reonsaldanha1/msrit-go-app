import 'package:flutter_test/flutter_test.dart';
import 'package:msrit_go/models/academic_models.dart';

void main() {
  group('CourseRecord attendance math', () {
    test('calculates percentage and classes needed for 75%', () {
      const course = CourseRecord(
        courseCode: 'CS63',
        courseName: 'Compiler Design',
        attendedClasses: 20,
        totalClasses: 30,
      );
      expect(course.attendancePercentage, closeTo(66.67, 0.01));
      // (20 + 10) / (30 + 10) = 30 / 40 = 75%
      expect(course.classesNeededFor75, 10);
      expect(course.classesCanMissFor75, 0);
    });

    test('calculates classes can miss while staying >= 85%', () {
      const course = CourseRecord(
        courseCode: 'CS61',
        courseName: 'Machine Learning',
        attendedClasses: 34,
        totalClasses: 36,
      );
      expect(course.attendancePercentage, greaterThan(85.0));
      // 34 / 0.85 = 40 -> can miss 40 - 36 = 4 classes
      expect(course.classesCanMissFor85, 4);
    });
  });

  group('AcademicSnapshot serialization & API payload', () {
    test('round-trips JSON cleanly', () {
      final original = AcademicSnapshot(
        syncedAt: DateTime.utc(2026, 12, 1, 10, 0),
        source: DataSource.portal,
        semesterLabel: 'Sem 6',
        cgpa: 8.9,
        courses: const [
          CourseRecord(
            courseCode: 'CS61',
            courseName: 'ML',
            attendedClasses: 30,
            totalClasses: 35,
            cieComponents: [
              CieComponent(label: 'IA 1', scored: 26, maxMarks: 30),
            ],
            cieTotal: 45,
            cieMax: 50,
          ),
        ],
      );

      final restored = AcademicSnapshot.fromJson(original.toJson());
      expect(restored.courses.length, 1);
      expect(restored.courses.first.courseCode, 'CS61');
      expect(restored.courses.first.cieComponents.first.scored, 26);
      expect(restored.cgpa, 8.9);
    });

    test('desktop push payload excludes all identity fields', () {
      final snapshot = AcademicSnapshot(
        syncedAt: DateTime.utc(2026, 12, 1, 10, 0),
        source: DataSource.portal,
        courses: const [
          CourseRecord(
            courseCode: 'CS61',
            courseName: 'ML',
            attendedClasses: 30,
            totalClasses: 35,
          ),
        ],
      );
      final payload = snapshot.toDesktopAcademicsPushPayload(appVersion: '1.0.0');
      expect(payload['schema_version'], 1);
      expect(payload.containsKey('usn'), isFalse);
      expect(payload.containsKey('name'), isFalse);
      expect(payload.containsKey('email'), isFalse);
      expect(payload.containsKey('mobile'), isFalse);
    });
  });
}
