import '../models/academic_models.dart';

class MockData {
  MockData._();

  static AcademicSnapshot createDemoSnapshot() {
    return AcademicSnapshot(
      semesterLabel: 'Sem 6 • B.E. CSE (Demo)',
      cgpa: 8.94,
      syncedAt: DateTime.now(),
      source: DataSource.demo,
      courses: const [
        CourseRecord(
          courseCode: 'CS61',
          courseName: 'Machine Learning & Pattern Recognition',
          attendedClasses: 34,
          totalClasses: 38,
          cieComponents: [
            CieComponent(label: 'IA 1', scored: 26, maxMarks: 30),
            CieComponent(label: 'IA 2', scored: 28, maxMarks: 30),
            CieComponent(label: 'Quiz / AAT', scored: 18, maxMarks: 20),
          ],
          cieTotal: 45,
          cieMax: 50,
        ),
        CourseRecord(
          courseCode: 'CS62',
          courseName: 'Distributed Systems & Cloud Computing',
          attendedClasses: 27,
          totalClasses: 34,
          cieComponents: [
            CieComponent(label: 'IA 1', scored: 22, maxMarks: 30),
            CieComponent(label: 'IA 2', scored: 25, maxMarks: 30),
            CieComponent(label: 'Assignment', scored: 17, maxMarks: 20),
          ],
          cieTotal: 40.5,
          cieMax: 50,
        ),
        CourseRecord(
          courseCode: 'CS63',
          courseName: 'Compiler Design',
          attendedClasses: 23,
          totalClasses: 33,
          cieComponents: [
            CieComponent(label: 'IA 1', scored: 19, maxMarks: 30),
            CieComponent(label: 'IA 2', scored: 21, maxMarks: 30),
            CieComponent(label: 'AAT', scored: 15, maxMarks: 20),
          ],
          cieTotal: 35,
          cieMax: 50,
        ),
        CourseRecord(
          courseCode: 'CS64',
          courseName: 'Cryptography & Network Security',
          attendedClasses: 31,
          totalClasses: 34,
          cieComponents: [
            CieComponent(label: 'IA 1', scored: 28, maxMarks: 30),
            CieComponent(label: 'IA 2', scored: 27, maxMarks: 30),
            CieComponent(label: 'Quiz', scored: 19, maxMarks: 20),
          ],
          cieTotal: 46.5,
          cieMax: 50,
        ),
        CourseRecord(
          courseCode: 'CSL66',
          courseName: 'Machine Learning Laboratory',
          attendedClasses: 11,
          totalClasses: 12,
          cieComponents: [
            CieComponent(label: 'Lab Record', scored: 24, maxMarks: 25),
            CieComponent(label: 'Lab Test', scored: 23, maxMarks: 25),
          ],
          cieTotal: 47,
          cieMax: 50,
        ),
      ],
    );
  }
}
