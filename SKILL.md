---
name: flutter-screen-previews
description: Render and inspect phone-sized PNGs from real Flutter widgets headlessly via `flutter test`. Use when designing, implementing, or revising visible Flutter UI, before handing off a screen, and whenever the user requests Flutter device previews. Don't use for native platform views (WebView, maps, camera, PDF plugins), full APK / native-plugin E2E runs, or pure non-visual Dart logic.
---

# Flutter screen previews

Render real production widgets inside `flutter test` — no emulator, simulator, physical phone, or app launch. Never substitute a generated mockup, HTML recreation, or stale screenshot.

> **References:**
> - Harness traps & snippets (`FontManifest.json`, `google_fonts`, `.SF Pro Text`, `monospace`, `precacheImage`, keyboard `viewInsets`, native DPR, mid-animation frames, `PREVIEW_DIR`): [`references/harness-recipes.md`](references/harness-recipes.md)
> - Visual memory, freshness hashes, approvals & index templates: [`references/visual-memory.md`](references/visual-memory.md)
> - Runnable zero-dependency example & reusable helper: [`example/test/preview_harness.dart`](example/test/preview_harness.dart) and [`example/test/preview_test.dart`](example/test/preview_test.dart)

## Decision tree

- **Need PNGs of Flutter widgets/screens during coding or review (CLI/agent)?** → Use this skill (`flutter test`).
- **Need an interactive browser workbench for humans while editing isolated widgets?** → Use `flutter widget-preview` (runs on Flutter Web; throws on `dart:io`, `dart:ffi`, and native plugins).
- **Need a running Android APK, native plugins, platform views, or real Impeller GPU output?** → Use `flutter-ghost-device` (`apksim`) or a physical device/emulator.

## Workflow

### 1. Inner loop (fast iterate)

1. Locate the production screen, its Flutter package (`pubspec.yaml`), and its normal entry point (verify the route actually renders that widget). Reuse existing test fixtures, font loaders, and render helpers.
2. Pump the production theme, fonts, icons, localization, and providers with deterministic sample data (fakes, fixed clocks, local images). Disable real network calls and transactions. Wrap the **entire app** in a keyed `RepaintBoundary` so navigator overlays, dialogs, and modal sheets appear. Turn off the debug banner.
3. Render at `390 × 844` logical pixels (`2×` scale) unless specified otherwise. Open the screen through its real controls and pump through transitions (use bounded pumps for ongoing animations).
4. **Open each PNG yourself.** Check clipping, missing glyphs/diacritics, overflow, spacing, contrast, typography, shadows, button placement, and displayed values. Fix issues and rerender after the last UI edit.
5. Keep throwaway iteration fast — skip visual-memory index updates until the screen is ready for handoff.

### 2. Handoff & visual memory

Follow [`references/visual-memory.md`](references/visual-memory.md):

1. Before editing an existing screen, check `previews/INDEX.md`, `previews/COMPONENTS.md`, `previews/DECISIONS.md`, and the closest 1–3 PNGs. Check source hashes; capture a fresh baseline if missing or stale.
2. Save the final reviewed run under `previews/history/<feature>/<screen>/<run>/` with descriptive filenames (state, theme, viewport, top/bottom insets) and a `REVIEW.md` containing source fingerprints (`git hash-object` or SHA-256).
3. Reread and update `previews/INDEX.md` (and `COMPONENTS.md` / `DECISIONS.md` as needed), preserving concurrent edits. Label renders **unreviewed** unless explicitly approved by the user.
4. Check `.gitignore` before leaving scratch PNGs under `previews/`. Remove only temporary test harnesses you created; preserve existing golden baselines.
5. Show the main PNGs inline with absolute paths (before/after pair for revisions), link secondary states, and disclose sample data and unrendered native surfaces. A headless preview establishes widget appearance only.

## Before sharing any preview

- **Real shadows:** Set `debugDisableShadows = false` before the first pump (restore in `finally`), assert it stays `false`, and inspect cards/sheets for solid shadow blocks or halos.
- **Real fonts & icons:** Load `FontManifest.json`, SDK `Roboto` + `MaterialIcons`, any `google_fonts` synthetic `Family_weight` names, and platform fallback faces (`CupertinoSystemText`, `CupertinoSystemDisplay`, `.SF Pro Text`, `.AppleSystemUIFont`, `monospace`). Check diacritics and currency symbols at full size.
- **Decoded images:** Replace network URLs with local fixtures (`flutter_test` returns HTTP 400). Call `precacheImage` inside `tester.runAsync` and pump before capture.
- **Realistic environment:** Match target platform, both brightness modes, locale, text scale, and **both top and bottom safe areas** (`top: 0, bottom: 0` and `top: 59, bottom: 34`). Test keyboard `viewInsets` separately (`padding.bottom = 0` while keeping `viewPadding.bottom`). Stress narrow viewports (`320 × 844`) and large text scale (`1.5×`) where layout is at risk.
- **Clean frame & zero errors:** Dismiss incidental focus/tooltips, settle or pick a fixed animation frame, assert `tester.takeException() == null`, verify pixel dimensions, and inspect the final PNG edges. Never edit a PNG, suppress Flutter errors, or alter app styling solely for capture.

## Capture recipe

Run one `testWidgets` per `(brightness, inset, state)` tuple so overflow and layout failures isolate cleanly. Copy [`example/test/preview_harness.dart`](example/test/preview_harness.dart) for a drop-in `loadPreviewFonts()` + `capturePreview()` helper, or start from this minimal pattern:

```dart
const viewport = Size(390, 844);
const scale = 2.0;

setUpAll(loadPreviewFonts); // See references/harness-recipes.md or example/test/preview_harness.dart

for (final brightness in Brightness.values) {
  for (final inset in [
    (top: 0.0, bottom: 0.0),
    (top: 59.0, bottom: 34.0),
  ]) {
    testWidgets('screen, ${brightness.name}, top${inset.top.round()}-bottom${inset.bottom.round()}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = viewport;
      final padding = FakeViewPadding(top: inset.top, bottom: inset.bottom);
      tester.view.viewPadding = padding;
      tester.view.padding = padding;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final previousShadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: key, child: app));
        await tester.pumpAndSettle(
          const Duration(milliseconds: 100),
          EnginePhase.sendSemanticsUpdate,
          const Duration(seconds: 5),
        );
        expect(debugDisableShadows, isFalse);
        expect(tester.takeException(), isNull);

        // Verify top and bottom geometry, not just PNG dimensions.
        expect(tester.getRect(find.text('Title')).top, greaterThanOrEqualTo(inset.top));
        final ctaGap = viewport.height - tester.getRect(find.byKey(const ValueKey('primary_cta'))).bottom;
        expect(ctaGap, inset.bottom > 16 ? inset.bottom : 16);

        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        expect(boundary.size, viewport);
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: scale);
          try {
            expect(image.width, (viewport.width * scale).ceil());
            expect(image.height, (viewport.height * scale).ceil());
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            final file = File(
              'previews/screen-${brightness.name}-390x844-top${inset.top.round()}-bottom${inset.bottom.round()}.png',
            );
            await file.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
          } finally {
            image.dispose();
          }
        });
      } finally {
        debugDisableShadows = previousShadows;
      }
    });
  }
}
```

Run `flutter test --no-pub test/your_preview_test.dart` (omit `--no-pub` if dependencies aren't resolved yet). Run multiple preview test files sequentially with `--concurrency=1`. Set `PREVIEW_DIR` to redirect outputs or `PREVIEW_DIR=none` for CI geometry-only runs (see `example/test/preview_harness.dart`).
