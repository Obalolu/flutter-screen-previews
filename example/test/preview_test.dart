// Renders the real screen to PNGs, with no emulator:
//   flutter test test/preview_test.dart
// Look in example/previews/ afterwards.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:preview_example/main.dart';

const viewport = Size(390, 844);
const scale = 2.0;

/// Widget tests draw every letter as a box until the real fonts are loaded.
Future<void> loadFonts() async {
  final folder = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(File('$folder/$f').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  }

  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

void main() {
  setUpAll(loadFonts);

  for (final brightness in Brightness.values) {
    for (final inset in [0.0, 34.0]) {
      testWidgets('order, ${brightness.name}, inset ${inset.round()}', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = viewport;
        tester.view.padding = FakeViewPadding(bottom: inset);
        tester.view.viewPadding = FakeViewPadding(bottom: inset);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        // Tests replace shadows with solid blocks unless told otherwise.
        final shadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          final key = GlobalKey();
          await tester.pumpWidget(RepaintBoundary(key: key, child: const OrderApp()));
          await tester.tap(find.byTooltip('Add Iced latte'));
          await tester.pumpAndSettle();
          expect(find.text('Pay for 4'), findsOneWidget);

          final gap = viewport.height - tester.getRect(find.byKey(const ValueKey('pay'))).bottom;
          expect(gap, inset > 16 ? inset : 16, reason: 'the inset counts toward the gap');

          await tester.runAsync(() async {
            final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
            final image = await box.toImage(pixelRatio: scale);
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            image.dispose();
            final file = File('previews/order-${brightness.name}-390x844-bottom${inset.round()}.png');
            await file.create(recursive: true);
            await file.writeAsBytes(png!.buffer.asUint8List());
          });
        } finally {
          debugDisableShadows = shadows;
        }
      });
    }
  }
}
