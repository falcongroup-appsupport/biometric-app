import 'package:flutter_test/flutter_test.dart';

import 'package:falcon_biometrics/main.dart';

void main() {
  testWidgets('Application initialization test',
          (WidgetTester tester) async {

        await tester.pumpWidget(
          const FalconBiometricApp(),
        );

        expect(
          find.text('FALCON GROUP'),
          findsOneWidget,
        );
      });
}