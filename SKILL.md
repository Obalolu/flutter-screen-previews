---
name: flutter-screen-previews
description: Render and show phone-sized PNGs from real Flutter widgets headlessly. Use when designing, implementing or revising visible Flutter UI, before handing off a screen, and whenever the user requests Flutter device previews.
---

# Flutter screen previews

Use Flutter widget tests. For previews, keep emulators, simulators, physical phones and app launches out of the workflow. Never substitute a generated mockup, HTML recreation or old screenshot.

1. Find the production screen and its normal entry point. Reuse existing test fixtures, font loaders and rendering helpers. Run from the Flutter package containing the screen, identified by its pubspec.yaml. In a monorepo, locate the correct package and use its SDK configuration. Verify the route actually uses the widget you render.
2. Use a temporary widget test if needed. Pump the production theme, fonts, icons, localization and providers. Supply deterministic sample accounts, prices and content through fakes. Disable real transactions and network side effects. Place a keyed RepaintBoundary around the entire app so navigator overlays and sheets appear. Turn off the debug banner.
3. Render once as soon as the layout is reviewable. Use 390 × 844 logical pixels by default and export at 2×. Use the user's requested dimensions when specified. Open the screen through its real controls and pump through transitions. Use bounded pumps for ongoing animations.
4. Open the PNG yourself. Compare it with the design or related screens. Check clipping, missing glyphs, overflow, spacing, typography, contrast, button placement and displayed values. Fix issues and rerender after the last UI edit. Include affected states and a narrow viewport when layout is at risk.
5. Leave fresh, clearly named PNGs under the Flutter package’s previews/ directory unless the project specifies a different output location. Remove only temporary harness files you created. Preserve existing golden baselines. Show the main previews inline in the final reply using absolute image paths, link additional states, and disclose sample data or missing native surfaces. If capture fails, explain the specific blocker. A headless preview establishes widget appearance only.

## Project visual memory

Before designing or editing UI, locate the project's preview folder. Follow project conventions first, then reuse an existing repository or package previews/ folder. Default to the Flutter package's previews/. Keep references within the current project. Search INDEX.md, history/ notes and existing PNG names by feature, state and UI pattern. Open the closest one to three images, including comparable screens from other features. Prefer explicitly approved references. Check current source for stale captures and follow the latest user directions and design specs. When revising an existing screen with no usable reference, capture its current state before editing if practical.

Compare hierarchy, typography, spacing, controls and interaction states with these references. Reuse the production components responsible for approved patterns. Preserve intentional differences. Compare before and after at matching viewport, inset, theme and state. Mention meaningful differences or unresolved inconsistencies in the handoff.

Save each reviewed render in a unique history/<feature>/<screen>/<run>/ folder with a descriptive filename including state, theme, viewport and bottom inset. Adapt the recipe path for the project. Keep previous versions intact. Add a short REVIEW.md beside the PNGs with relative links, UTC date, source widget and path, revision and local edits, fixture, scale, theme, locale, insets, searchable component tags, reference links and relevant decisions. Add a relative link to the run in previews/INDEX.md, preserving existing entries. Use explicit user approval to mark a particular version approved. Otherwise label it unreviewed. Record requested corrections on rejected versions so future agents skip them as style examples. Before updating shared indexes, reread them and preserve concurrent edits. Check relative links. Keep sample data anonymous and storage local unless asked to share.

For bottom-anchored controls render both 0 and 34 logical pixels of bottom inset. At test DPR 1 set tester.view.padding and tester.view.viewPadding to FakeViewPadding(bottom: inset) before pumping and register resetPadding and resetViewPadding in tearDown. Check the effective gap is max(inset, design gap) and handle keyboard insets separately.

## Component reuse and review

- Before editing, search previews/COMPONENTS.md and source by role, including shared widgets, theme extensions and equivalent screens. Inspect the closest rendered example and its implementation. Prefer an existing component with the same behavior and accessibility. Respect private feature boundaries. Treat visual similarity as a lead, not proof of shared code.
- Keep COMPONENTS.md compact. Create it on first use. Index each affected pattern by role, widget symbol, relative source link, representative render and context or exceptions. Link the latest approved example separately from unreviewed candidates. Avoid duplicate rows.
- Consult previews/DECISIONS.md before choosing styles. Append dated, scoped user decisions with the affected pattern, requested change, reason when supplied, and reference links. Distinguish explicit approvals, corrections and proposals. Supersede older guidance with a link when it changes. Never infer approval from silence.
- Check freshness before reusing a render. In REVIEW.md record the commit and source fingerprints for the widget, relevant shared styles, assets and fixture when available. Record relative paths and hashes at capture time using git hash-object for each input or SHA-256 outside Git. Keep a reproducible fixture description when removing temporary code. Compare current hashes before reuse. If inputs changed, mark the reference stale. Missing provenance means unknown. Recapture before using stale or unknown images as current-state evidence. Keep approved historical references available for design intent.
- For revisions reuse a verified current baseline or capture the original before editing, then capture the corrected version under identical conditions. Show the main before/after pair together with concise differences. If an original is unavailable say so. For new screens show the final state and cite the closest reference.
- Check comparable roles for unintended differences in margins, type, colors, radius, elevation, action placement and interaction states. Verify suspicious differences against layout bounds and actual theme values. Preserve intentional exceptions. Avoid claiming exact measurements from a screenshot alone.
- Exercise affected states such as populated, loading, empty, error, disabled, selected and retry. Check both supported brightness modes. Stress variable content with realistic long names, localized prices, long translations and increased text scale on a narrow viewport. Use representative combinations and prioritize the changed behavior. Record exactly which variants were rendered and link secondary images. Keep the default review concise.

## Before sharing any preview

- Enable real shadows before the first pump. Check existing golden helpers for overrides and pass their real-shadow option. Assert shadows remain enabled at capture. Inspect elevation, gradients, blur and rounded edges at full resolution for solid strips, halos and clipped shadows.
- Load the real font families and weights, icon fonts, local images and SVGs. Wait for image decoding and final paint. Check for fallback boxes, missing currency symbols, substituted fonts, placeholders, broken assets and unintended loading states.
- Match the target platform, brightness, locale, text scale and safe-area insets. Apply insets once. Check the first and last visible elements, avatar and header crops, keyboard overlap, bottom actions, sheets and scrolling. Start at the intended scroll offset. Capture long screens in separate labeled views instead of losing the top to reveal the bottom.
- Verify the requested state and selected controls, dismiss incidental focus, tooltips and debug overlays, and wait for animations to finish. For intentional loading or motion states use a fixed frame. Check the saved image dimensions and inspect each final PNG at full size, including the edges.
- Treat unexpected artifacts as failed previews even when the test passes. Diagnose the harness first. Correct production UI only for confirmed in-scope defects. Rerender and verify before sharing. Never hide defects by editing the PNG, suppressing Flutter errors or changing app styling solely for capture. Label any unavoidable rendering limitation.

## Capture recipe

Use this inside testWidgets with dart:io, dart:ui as ui, Flutter rendering, material and flutter_test imports. Replace app with the configured application. Set the actual feature, screen, state and theme in the output path. The recipe remounts the app per inset. Recreate disposable providers and reset fixture state, navigation and scroll position each time. For long-lived animations replace pumpAndSettle with bounded pumps and assert the expected frame. Verify the screen-specific control position with tester.getRect or getBottomLeft. A correct PNG size alone cannot verify safe-area behavior.

```dart
const viewport = Size(390, 844);
const scale = 2.0;
tester.view.devicePixelRatio = 1;
tester.view.physicalSize = viewport;
addTearDown(tester.view.resetPhysicalSize);
addTearDown(tester.view.resetDevicePixelRatio);
addTearDown(tester.view.resetPadding);
addTearDown(tester.view.resetViewPadding);
final previousShadowSetting = debugDisableShadows;
debugDisableShadows = false;
try {
  final run = await tester.runAsync(() async {
    final root = Directory('previews/history/feature/screen');
    await root.create(recursive: true);
    return root.createTemp('run-');
  });
  expect(run, isNotNull);
  for (final inset in [0, 34]) {
    final padding = FakeViewPadding(bottom: inset.toDouble());
    tester.view.viewPadding = padding;
    tester.view.padding = padding;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: app));
    // Repeat the navigation and fixture setup here for each fresh tree.
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(debugDisableShadows, isFalse);
    expect(tester.takeException(), isNull);
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    expect(boundary.size, viewport);
    final path = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: scale);
      try {
        expect(image.width, (viewport.width * scale).ceil());
        expect(image.height, (viewport.height * scale).ceil());
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dimensions = '${viewport.width.toInt()}x${viewport.height.toInt()}';
        final file = File('${run!.path}/state-light-${dimensions}-bottom$inset.png');
        await file.writeAsBytes(bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
        return file.path;
      } finally {
        image.dispose();
      }
    });
    expect(path, isNotNull);
    debugPrint('Preview: $path');
  }
} finally {
  debugDisableShadows = previousShadowSetting;
}
```

Run `flutter test --no-pub test/your_preview_test.dart` with the project's configured SDK and resolved dependencies. Run multiple preview tests sequentially with `--concurrency=1`.
