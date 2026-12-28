// Renders the real OrderScreen to PNGs with no emulator:
//   flutter test test/preview_test.dart
// Skip writing PNGs in CI (keep layout/geometry assertions):
//   PREVIEW_DIR=none flutter test test/preview_test.dart
//
// Look in example/previews/ afterwards.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:preview_example/main.dart';

import 'preview_harness.dart';

const _phone = Size(390, 844);
const _narrow = Size(320, 844);

void main() {
  setUpAll(loadPreviewFonts);

  // 1–4. Core matrix: light/dark × no inset vs iPhone Dynamic Island + indicator.
  // OrderApp ships both themes. List only the ones your app has.
  for (final brightness in [Brightness.light, Brightness.dark]) {
    for (final insets in [PreviewInsets.zero, PreviewInsets.iphone]) {
      testWidgets('order, ${brightness.name}, ${insets.label}', (tester) async {
        await capturePreview(
          tester,
          app: const OrderApp(),
          viewport: _phone,
          brightness: brightness,
          insets: insets,
          fileName:
              'order-${brightness.name}-390x844-${insets.label}.png',
          interact: (tester) async {
            await tester.tap(find.byTooltip('Add Iced latte'));
            await tester.pumpAndSettle();
            expect(find.text('Pay for 4'), findsOneWidget);

            expectClearsTopInset(tester, find.text('Your order'), insets);
            expectBottomGap(
              tester,
              find.byKey(const ValueKey('pay')),
              viewport: _phone,
              insets: insets,
              designGap: 16,
            );
          },
        );
      });
    }
  }

  // 5. Stress test: narrow viewport + 1.5× accessibility text scale.
  testWidgets('order, narrow 320, text 1.5x', (tester) async {
    await capturePreview(
      tester,
      app: const OrderApp(),
      viewport: _narrow,
      insets: PreviewInsets.iphone,
      textScaleFactor: 1.5,
      fileName: 'order-light-320x844-text1.5x-top59-bottom34.png',
      interact: (tester) async {
        expectClearsTopInset(
          tester,
          find.text('Your order'),
          PreviewInsets.iphone,
        );
        expectWithinViewport(
          tester,
          find.byKey(const ValueKey('pay')),
          viewport: _narrow,
        );
      },
    );
  });

  // 6. Overlay capture: modal bottom sheet with iOS platform styling.
  testWidgets('order summary sheet, iOS', (tester) async {
    await capturePreview(
      tester,
      app: const OrderApp(),
      viewport: _phone,
      insets: PreviewInsets.iphone,
      platform: TargetPlatform.iOS,
      fileName: 'order-sheet-ios-light-390x844-top59-bottom34.png',
      interact: (tester) async {
        await tester.tap(find.byTooltip('Add Iced latte'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('order_sheet')), findsOneWidget);
        expectBottomGap(
          tester,
          find.byKey(const ValueKey('confirm_order')),
          viewport: _phone,
          insets: PreviewInsets.iphone,
          designGap: 16,
        );
        expectWithinViewport(
          tester,
          find.byKey(const ValueKey('confirm_order')),
          viewport: _phone,
        );
      },
    );
  });
}
