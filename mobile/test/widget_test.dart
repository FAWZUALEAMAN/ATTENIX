import 'package:flutter_test/flutter_test.dart';
import 'package:attenix/main.dart';

void main() {
  testWidgets('ATTENIX sign-in uses ID/DOB and hides forgot password', (WidgetTester tester) async {
    await tester.pumpWidget(const AttenixApp());
    await tester.pumpAndSettle();

    expect(find.text('Sign in to ATTENIX'), findsOneWidget);
    expect(find.text('Super admin'), findsOneWidget);
    expect(find.text('Password (DOB: DDMMYYYY)'), findsOneWidget);
    expect(find.text('Forgot password?'), findsNothing);
    expect(find.text('FAC'), findsNothing);
    expect(find.text('STU'), findsNothing);
  });
}
