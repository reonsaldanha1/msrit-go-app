import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:msrit_go/main.dart';
import 'package:msrit_go/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('MSRIT GO renders Attendance, CIE Marks, and Settings tabs',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'msrit_go_demo_mode_enabled': true});
    FlutterSecureStorage.setMockInitialValues({});

    final controller = AppController();
    await controller.initialize(syncApiOnStart: false);

    await tester.pumpWidget(MsritGoApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('MSRIT GO'), findsOneWidget);
    expect(find.text('OVERALL ATTENDANCE'), findsOneWidget);

    await tester.tap(find.text('CIE Marks'));
    await tester.pumpAndSettle();
    expect(find.text('CS61'), findsWidgets);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Contineo Portal Credentials'), findsOneWidget);
  });
}
