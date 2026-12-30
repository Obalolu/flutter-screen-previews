---
name: flutter-screen-previews
description: Render and inspect phone-sized PNGs from real Flutter widgets headlessly via `flutter test`. Use when designing, implementing, or revising visible Flutter UI, before handing off a screen, whenever the user requests Flutter device previews, and when the user asks to set up this skill in a project. Don't use for native platform views (WebView, maps, camera, PDF plugins), full APK / native-plugin E2E runs, or pure non-visual Dart logic.
---

# Flutter screen previews

Render real production widgets inside `flutter test` — no emulator, simulator, physical phone, or app launch. Never substitute a generated mockup, HTML recreation, or stale screenshot.

> **References:**
> - Harness traps & snippets (`FontManifest.json`, `google_fonts`, `.SF Pro Text`, `monospace`, `precacheImage`, keyboard `viewInsets`, native DPR, mid-animation frames, `PREVIEW_DIR`, small copies and `PREVIEW_BASELINE`): [`references/harness-recipes.md`](references/harness-recipes.md)
> - Visual memory, freshness hashes, approvals & index templates: [`references/visual-memory.md`](references/visual-memory.md)
> - Runnable zero-dependency example & reusable helper: [`example/test/preview_harness.dart`](example/test/preview_harness.dart) and [`example/test/preview_test.dart`](example/test/preview_test.dart)

## Decision tree

- **Need PNGs of Flutter widgets/screens during coding or review (CLI/agent)?** → Use this skill (`flutter test`).
- **Need an interactive browser workbench for humans while editing isolated widgets?** → Use `flutter widget-preview` (runs on Flutter Web; throws on `dart:io`, `dart:ffi`, and native plugins).
- **Need a running Android APK, native plugins, platform views, or real Impeller GPU output?** → Use `flutter-ghost-device` (`apksim`) or a physical device/emulator.

## Project setup

When the user asks to set up this skill in a project, add this line to the project's agent instructions so later sessions use it without a reminder:

```markdown
Use the flutter-screen-previews skill for visible UI changes. Show me fresh PNGs before calling a screen done.
```

1. Look for `CLAUDE.md` and `AGENTS.md` at the repository root. If either already names `flutter-screen-previews`, leave that file alone.
2. Append the line to each one that exists. If one is a symlink to the other, or imports it (`@AGENTS.md`), edit only the shared file.
3. If neither exists, create the one the current agent reads: `CLAUDE.md` for Claude Code, `AGENTS.md` for most others.
4. Change nothing else in the file, tell the user which file you changed, and don't commit it unless asked.

If the skill is used in a project that was never set up, finish the UI work first, then offer to add the line, once. If the user says no, record that in `previews/DECISIONS.md` and don't offer again. Never edit these files without the user's request or yes.

## Workflow

### 1. Inner loop (fast iterate)

1. Locate the production screen, its Flutter package (`pubspec.yaml`), and its normal entry point (verify the route actually renders that widget). Reuse existing test fixtures, font loaders, and render helpers.
2. Pump the production theme, fonts, icons, localization, and providers with deterministic sample data (fakes, fixed clocks, local images). Disable real network calls and transactions. Wrap the **entire app** in a keyed `RepaintBoundary` so navigator overlays, dialogs, and modal sheets appear. Turn off the debug banner.
3. Find out which themes the app ships (see [Themes](#themes)) and render only those.
4. Render at `390 × 844` logical pixels (`2×` scale) unless specified otherwise. Open the screen through its real controls and pump through transitions (use bounded pumps for ongoing animations).
5. **Look at the result yourself**, following [What to open](#what-to-open). Check clipping, missing glyphs/diacritics, overflow, spacing, contrast, typography, shadows, button placement, and displayed values. Fix issues and rerender after the last UI edit.
6. Keep throwaway iteration fast — skip visual-memory index updates until the screen is ready for handoff.

### 2. Handoff & visual memory

Follow [`references/visual-memory.md`](references/visual-memory.md):

1. Before editing an existing screen, check `previews/INDEX.md`, `previews/COMPONENTS.md`, `previews/DECISIONS.md`, and the closest 1–3 PNGs. Check source hashes; capture a fresh baseline if missing or stale.
2. Save the final reviewed run under `previews/history/<feature>/<screen>/<run>/` with descriptive filenames (state, theme, viewport, top/bottom insets) and a `REVIEW.md` containing source fingerprints (`git hash-object` or SHA-256).
3. Reread and update `previews/INDEX.md` (and `COMPONENTS.md` / `DECISIONS.md` as needed), preserving concurrent edits. Label renders **unreviewed** unless explicitly approved by the user.
4. Check `.gitignore` before leaving scratch PNGs under `previews/`. Remove only temporary test harnesses you created; preserve existing golden baselines.
5. Show the main PNGs inline with absolute paths (before/after pair for revisions), link secondary states, and disclose sample data and unrendered native surfaces. A headless preview establishes widget appearance only.

## What to open

Rendering is cheap; opening pictures is not. Every PNG you open is image input the user pays for, and a `390 × 844` screen at 2× costs about four times its 1× copy. Render every variant so the geometry and overflow checks run, but open only what can tell you something new.

`capturePreview()` saves a 1× copy of each picture under `small/` and prints what changed:

```text
Preview: previews/order-dark-390x844-top0-bottom0.png (unchanged since last render)
Preview: previews/order-sheet-390x844-top59-bottom34.png (changed 1.82% since last render, x 0-390, y 512-735)
```

1. **While iterating**, open the `small/` copy of one representative variant. Leave the other themes, insets and sizes until the layout has settled, unless the edit targets them.
2. **Open the full-size PNG** when the small one looks off, or when the change involves fine detail: diacritics, small text, currency symbols, hairlines, icons, shadows. A small copy can hide a missing underdot, so never clear those from it.
3. **Skip a picture marked unchanged** only if you already looked at the version it was compared with, or the user approved it. "Unchanged" means the same pixels, not a good screen. If you expected a change, the edit didn't reach this screen: find out why.
4. **When a changed range covers more than you meant to touch**, look at the rest of it too.
5. **Before handoff**, open the full-size PNG of each main picture you will show, and at least the small copy of every other new or changed variant.

When revising an approved screen, set `PREVIEW_BASELINE` to that run's folder and keep the filenames the same, so pictures are compared with the approved version instead of the last render. In a project with its own harness, add the same two things (see [`references/harness-recipes.md`](references/harness-recipes.md)).

## Themes

Render the themes the app really has. Never invent one to fill a light/dark pair.

- Read the production `MaterialApp` / `CupertinoApp` and any theme setting: `theme`, `darkTheme`, `themeMode`, a theme controller or in-app theme picker.
- **Light and dark both reachable by users** → render both.
- **Only one** (light-only, dark-only, or `themeMode` fixed to one) → render that one and say so in the handoff. A dark-only app may set its dark colours in `theme`.
- **Custom themes** (sepia, high contrast) → render the ones the change affects.
- Setting the platform to dark does not create a dark mode. If the app has no dark theme, that render is the same light screen with a misleading filename.
- Don't add a `darkTheme`, dark colours or a theme switch unless the user asks for one.

## Before sharing any preview

- **Real shadows:** Set `debugDisableShadows = false` before the first pump (restore in `finally`), assert it stays `false`, and inspect cards/sheets for solid shadow blocks or halos.
- **Real fonts & icons:** Load `FontManifest.json`, SDK `Roboto` + `MaterialIcons`, any `google_fonts` synthetic `Family_weight` names, and platform fallback faces (`CupertinoSystemText`, `CupertinoSystemDisplay`, `.SF Pro Text`, `.AppleSystemUIFont`, `monospace`). Check diacritics and currency symbols at full size.
- **Decoded images:** Replace network URLs with local fixtures (`flutter_test` returns HTTP 400). Call `precacheImage` inside `tester.runAsync` and pump before capture.
- **Realistic environment:** Match target platform, every theme the app ships (and no others), locale, text scale, and **both top and bottom safe areas** (`top: 0, bottom: 0` and `top: 59, bottom: 34`). Test keyboard `viewInsets` separately (`padding.bottom = 0` while keeping `viewPadding.bottom`). Stress narrow viewports (`320 × 844`) and large text scale (`1.5×`) where layout is at risk.
- **Clean frame & zero errors:** Dismiss incidental focus/tooltips, settle or pick a fixed animation frame, assert `tester.takeException() == null`, verify pixel dimensions, and inspect the final PNG edges. Never edit a PNG, suppress Flutter errors, or alter app styling solely for capture.

## Capture recipe

Run one `testWidgets` per `(brightness, inset, state)` tuple so overflow and layout failures isolate cleanly. Copy [`example/test/preview_harness.dart`](example/test/preview_harness.dart) for a drop-in `loadPreviewFonts()` + `capturePreview()` helper, or start from this minimal pattern:

```dart
const viewport = Size(390, 844);
const scale = 2.0;
// Only the modes this app ships. Drop one if the app is light-only or dark-only.
const modes = [Brightness.light, Brightness.dark];

setUpAll(loadPreviewFonts); // See references/harness-recipes.md or example/test/preview_harness.dart

for (final brightness in modes) {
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

Run `flutter test --no-pub test/your_preview_test.dart` (omit `--no-pub` if dependencies aren't resolved yet). Run multiple preview test files sequentially with `--concurrency=1`. Set `PREVIEW_DIR` to redirect outputs, `PREVIEW_BASELINE` to compare with an earlier run, or `PREVIEW_DIR=none` for CI geometry-only runs (see `example/test/preview_harness.dart`).
