import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_erp_mobile/core/biometrics/live_camera_stream_viewport.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('LiveCameraStreamViewport renders cleanly without scanning beam overlay', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: LiveCameraStreamViewport(height: 145),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('CAMERA ACTIVE'), findsOneWidget);
    expect(find.text('Camera Ready'), findsOneWidget);

    // Ensure the old animated scanning beam Positioned(left: 20, right: 20) line is gone
    expect(
      find.descendant(
        of: find.byType(LiveCameraStreamViewport),
        matching: find.byType(AnimatedBuilder),
      ),
      findsNothing,
    );
    final twoPxLines = tester.widgetList<Container>(find.byType(Container)).where((c) {
      final box = c.constraints;
      return box != null && box.maxHeight == 2 && box.minHeight == 2;
    });
    expect(twoPxLines, isEmpty);
  });
}
