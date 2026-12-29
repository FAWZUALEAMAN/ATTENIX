import 'package:flutter_test/flutter_test.dart';
import 'package:attenix/main.dart';

void main() {
  testWidgets('ATTENIX sign-in, faculty flow, and student view smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const AttenixApp());
    await tester.pumpAndSettle();

    expect(find.text('Sign in to ATTENIX'), findsOneWidget);
    expect(find.text('FAC'), findsOneWidget);
    expect(find.text('STU'), findsOneWidget);

    // Jump into Faculty Today
    await tester.ensureVisible(find.text('FAC'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('FAC'));
    await tester.pumpAndSettle();

    expect(find.text('Day Order IV'), findsOneWidget);
    expect(find.text('III BCA · A + B'), findsAtLeastNWidgets(1));
    expect(find.text('Take attendance'), findsOneWidget);

    // Verify Take Attendance opens with merged section tabs
    await tester.ensureVisible(find.text('Take attendance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take attendance'));
    await tester.pumpAndSettle();
    expect(find.text('All 85'), findsOneWidget);
    expect(find.text('A 45'), findsOneWidget);
    expect(find.text('B 40'), findsOneWidget);
  });
}
