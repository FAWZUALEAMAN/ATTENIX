import 'package:flutter_test/flutter_test.dart';
import 'package:attenix/main.dart';

void main() {
  testWidgets('ATTENIX clean sign-in screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const AttenixApp());
    await tester.pumpAndSettle();

    expect(find.text('Sign in to ATTENIX'), findsOneWidget);
    expect(find.text('Super admin'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    // Sample demo role chips should be removed
    expect(find.text('FAC'), findsNothing);
    expect(find.text('STU'), findsNothing);
  });
}
