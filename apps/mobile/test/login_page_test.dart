import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_erp_mobile/features/authentication/presentation/pages/login_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('LoginPage renders desktop branding panel without scanning laser beam', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginPage(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.text('SAARK EXPLORATION'), findsOneWidget);
    expect(find.text('PRIVATE LIMITED'), findsOneWidget);

    // Ensure only the left branding panel renders the background asset
    final bgImages = tester.widgetList<Image>(find.byType(Image)).where((img) {
      final prov = img.image;
      return prov is AssetImage && prov.assetName == 'assets/images/erp_security_panel.jpg';
    });
    expect(bgImages.length, 1);

    // Ensure the 80px-tall scanning laser beam overlay is absent
    final beamContainers = tester.widgetList<Container>(find.byType(Container)).where((c) {
      final dec = c.decoration;
      return dec is BoxDecoration &&
          dec.gradient is LinearGradient &&
          c.constraints?.maxHeight == 80 &&
          c.constraints?.minHeight == 80;
    });
    expect(beamContainers, isEmpty);
  });
}
