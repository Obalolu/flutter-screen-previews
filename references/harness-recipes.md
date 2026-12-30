# Test Harness Recipes

Drop-in Dart snippets for the traps that make headless `flutter test` renders lie. All snippets target Flutter 3.10+ (`tester.view` / `TestFlutterView`) and Dart 3.8+.

## 1. Load Real Fonts (`FontManifest.json` + SDK fallback)

Widget tests replace missing fonts with the `FlutterTest` placeholder font (solid blocks — formerly `Ahem`) and launch `flutter_tester` with `--use-test-fonts --disable-asset-fonts` and an empty `FONTCONFIG_FILE`.

Use `loadPreviewFonts()` in `setUpAll` to load every font declared in your app and package dependencies (custom fonts, reader serifs, `CupertinoIcons`), then fall back to the SDK's `Roboto` and `MaterialIcons` when not already loaded:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _resolveMaterialFontsDir() {
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    final dir = Directory('$envRoot/bin/cache/artifacts/material_fonts');
    if (dir.existsSync()) return dir;
  }

  // Fallback when running under a wrapper or IDE that unsets FLUTTER_ROOT.
  var current = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    final candidate = Directory('${current.path}/bin/cache/artifacts/material_fonts');
    if (candidate.existsSync()) return candidate;
    final parent = current.parent;
    if (parent.path == current.path) break;
    current = parent;
  }

  throw StateError(
    'Could not locate bin/cache/artifacts/material_fonts. '
    'Set FLUTTER_ROOT or run via `flutter test`.',
  );
}

Future<void> loadPreviewFonts({
  Map<String, List<String>> extraAssetFonts = const {},
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loadedFamilies = <String>{};

  try {
    final manifestJson = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestJson) as List<dynamic>;
    for (final entry in manifest.whereType<Map<String, dynamic>>()) {
      final family = entry['family'] as String?;
      final fonts = entry['fonts'] as List<dynamic>?;
      if (family == null || fonts == null) continue;

      final loader = FontLoader(family);
      var added = 0;
      for (final font in fonts.whereType<Map<String, dynamic>>()) {
        final asset = font['asset'] as String?;
        if (asset == null) continue;
        try {
          final data = await rootBundle.load(asset);
          loader.addFont(Future.value(data));
          added++;
        } catch (_) {
          // Skip unavailable assets; SDK fallback covers MaterialIcons/Roboto.
        }
      }
      if (added > 0) {
        await loader.load();
        loadedFamilies.add(family);
      }
    }
  } catch (_) {
    // No FontManifest.json in minimal packages; continue to SDK fallback.
  }

  for (final MapEntry(key: family, value: assets) in extraAssetFonts.entries) {
    final loader = FontLoader(family);
    for (final asset in assets) {
      final data = await rootBundle.load(asset);
      loader.addFont(Future.value(data));
    }
    await loader.load();
    loadedFamilies.add(family);
  }

  final fontsDir = _resolveMaterialFontsDir();
  Future<void> loadFromSdk(String family, List<String> files) async {
    if (loadedFamilies.contains(family)) return;
    final loader = FontLoader(family);
    for (final name in files) {
      final bytes = await File('${fontsDir.path}/$name').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
    loadedFamilies.add(family);
  }

  const robotoFiles = [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Italic.ttf',
  ];
  for (final family in [
    'Roboto',
    'CupertinoSystemText',
    'CupertinoSystemDisplay',
    '.SF Pro Text',
    '.SF Pro Display',
    '.AppleSystemUIFont',
    'Segoe UI',
  ]) {
    await loadFromSdk(family, robotoFiles);
  }
  await loadFromSdk('MaterialIcons', ['MaterialIcons-Regular.otf']);
}
```

### Projects using `google_fonts` (including synthetic family names)

`AutomatedTestWidgetsFlutterBinding` blocks outbound HTTP, so runtime font fetching fails silently. Bundle the `.ttf`/`.otf` files under `assets/fonts/`, declare them in `pubspec.yaml`, and disable runtime fetching before pumping:

```dart
GoogleFonts.config.allowRuntimeFetching = false;
```

Even with bundled `.ttf` assets, `GoogleFonts.<family>(fontWeight: ...)` often looks up **synthetic family names** like `PlusJakartaSans_regular`, `PlusJakartaSans_500`, `PlusJakartaSans_600`, `PlusJakartaSans_700`. Register them with `FontLoader` too (either via `extraAssetFonts` or a short loop):

```dart
const dir = 'assets/fonts/PlusJakartaSans-';
for (final entry in {
  'regular': 'Regular',
  '500': 'Medium',
  '600': 'SemiBold',
  '700': 'Bold',
}.entries) {
  final loader = FontLoader('PlusJakartaSans_${entry.key}')
    ..addFont(rootBundle.load('$dir${entry.value}.ttf'));
  await loader.load();
}
```

### Platform fallback faces (`CupertinoSystem*`, `.SF Pro Text`, `.AppleSystemUIFont`, `monospace`)

- Under `TargetPlatform.iOS`, Flutter's Material and Cupertino typography use **`CupertinoSystemText`** and **`CupertinoSystemDisplay`** (older code/themes may also use **`.SF Pro Text`** / **`.SF Pro Display`**), macOS uses **`.AppleSystemUIFont`**, and Windows uses **`Segoe UI`**. Without registering those aliases to `Roboto` (above), every untagged string renders as placeholder blocks the moment you override `debugDefaultTargetPlatformOverride`.
- Inline code, logs, and numeric citation chips often request `'monospace'`, which is absent in `flutter_tester`. Bundle a small monospace `.ttf` in test assets (or conditionally load a host system font such as `/System/Library/Fonts/Menlo.ttc` on macOS) and register it under `FontLoader('monospace')`.

### Real font faces & non-ASCII glyph checks

- Bundle actual SemiBold, Bold, and Italic `.ttf` weights whenever the design uses them; otherwise Skia synthesizes faux bold/italic that skews spacing and line breaks.
- Inspect non-ASCII diacritics, currency symbols (`₦`, `€`, `£`, `¥`), and localized names (e.g., `Ọlọ́run`, `Adébáyọ̀`) at full resolution — some display fonts lack extended glyphs or mark anchors, causing fallback squares or displaced tone marks.

## 2. Blocked Network & Async Image Decoding

`flutter_test` overrides `HttpClient` to return **HTTP 400** for every request. Swap `NetworkImage` URLs for `AssetImage`, `MemoryImage`, or deterministic local fixture bytes inside your fake repositories/providers.

Raster images (book covers, avatars, thumbnails) decode asynchronously and render blank if captured immediately. Precache them inside `tester.runAsync`, then pump a frame:

```dart
final context = tester.element(find.byType(MaterialApp));
await tester.runAsync(() async {
  await precacheImage(const AssetImage('assets/fixtures/cover.png'), context);
});
await tester.pump();
```

If images are rendered lazily inside a `ListView` or `GridView`, pump once so the widgets mount before collecting `Image` widgets (or precache known fixture providers ahead of time).

## 3. Safe-Area Insets (Top + Bottom) & Keyboard `viewInsets`

Default viewport checks should test **both** zero insets and a realistic notched phone:

| Preset | `FakeViewPadding` | What it catches |
| --- | --- | --- |
| No inset | `FakeViewPadding.zero` | Missing minimum breathing room (`design gap`) |
| iPhone Dynamic Island + home indicator | `FakeViewPadding(top: 59, bottom: 34)` | Custom headers under status bar/island; double-padded or cramped bottom CTAs |
| Android gesture nav (optional) | `FakeViewPadding(top: 24, bottom: 24)` or `top: 48, bottom: 24` | Android cutout and gesture-pill overlap |

Avoid double-padding bottom buttons by using `SafeArea(top: false, minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: ...)` so the effective gap is `max(bottomInset, 16)`, never `bottomInset + 16`.

Assert actual geometry instead of trusting PNG dimensions alone:

```dart
final titleTop = tester.getRect(find.text('Screen title')).top;
expect(titleTop, greaterThanOrEqualTo(inset.top), reason: 'header must clear top safe area');

final ctaRect = tester.getRect(find.byKey(const ValueKey('primary_cta')));
final bottomGap = viewport.height - ctaRect.bottom;
expect(bottomGap, inset.bottom > 16 ? inset.bottom : 16, reason: 'inset counts toward gap');
expect(ctaRect.bottom, lessThanOrEqualTo(viewport.height));
expect(ctaRect.right, lessThanOrEqualTo(viewport.width));
```

### Simulating the Soft Keyboard

When a keyboard covers the bottom of the screen, `viewPadding` keeps the hardware safe area while `padding.bottom` drops to `0` (because the keyboard obscures the home indicator):

```dart
const topInset = 59.0;
const bottomInset = 34.0;
const keyboardHeight = 300.0;

tester.view.viewPadding = const FakeViewPadding(top: topInset, bottom: bottomInset);
tester.view.padding = const FakeViewPadding(top: topInset, bottom: 0);
tester.view.viewInsets = const FakeViewPadding(bottom: keyboardHeight);
addTearDown(tester.view.reset);
```

Always handle `viewInsets` (keyboard) separately from hardware `padding`/`viewPadding`.

## 4. Platform, Brightness, Text Scale & Locale Overrides

```dart
// Target platform (MUST be reset to null in finally or Flutter fails the test!)
final previousPlatform = debugDefaultTargetPlatformOverride;
debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

// Brightness, text scale, and locale. Use dark only if the app ships a dark theme.
tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
tester.platformDispatcher.textScaleFactorTestValue = 1.6;
tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
addTearDown(tester.platformDispatcher.clearLocalesTestValue);

try {
  // pump & capture
} finally {
  debugDefaultTargetPlatformOverride = previousPlatform;
}
```

Import `debugDefaultTargetPlatformOverride` from `package:flutter/foundation.dart`.

> **Tip:** Prefer `tester.platformDispatcher.textScaleFactorTestValue` or wrapping the app root in `MediaQuery` with `TextScaler.linear(scale)` when stressing narrow viewports (e.g., `320 × 568` or `360 × 800`). Never clamp the app's text scale to silence an overflow.

## 5. `devicePixelRatio = 1` vs Native DPR (`2.0` / `3.0`)

Setting `tester.view.devicePixelRatio = 1`, `physicalSize = viewport`, and exporting with `boundary.toImage(pixelRatio: 2.0)` keeps `FakeViewPadding` in logical pixels and produces sharp vector graphics and text.

**Trade-off:** Inside the widget tree, `MediaQuery.devicePixelRatio` reads `1.0`, so:
- `AssetImage` picks `1.0x` raster variants instead of `2.0x`/`3.0x` (can look slightly soft when scaled 2×).
- Hairline borders sized with `1 / devicePixelRatio` render at `1.0` logical px (twice as thick as on a 2× phone).

When high-DPI raster assets or hairline precision matter, run at native DPR and multiply both `physicalSize` and `FakeViewPadding` by `dpr`:

```dart
const viewport = Size(390, 844);
const dpr = 2.0;
tester.view.devicePixelRatio = dpr;
tester.view.physicalSize = viewport * dpr;
tester.view.viewPadding = FakeViewPadding(top: 59 * dpr, bottom: 34 * dpr);
tester.view.padding = FakeViewPadding(top: 59 * dpr, bottom: 34 * dpr);
// ...
final image = await boundary.toImage(pixelRatio: dpr); // 780 × 1688 px
```

## 6. Ongoing Animations, Mid-Transition Frames & Deterministic Data

- `pumpAndSettle()` times out on infinite animations (progress spinners, shimmers, blinking cursors, pulsing badges). Use bounded pumps instead:

  ```dart
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  ```

- To review motion (for example, a sliding segmented pill or drawer transition), capture **before → mid-flight → after** frames by pumping fixed durations after the tap:

  ```dart
  await saveFrame('1-before.png');
  await tester.tap(find.text('Yearly'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50)); // mid-slide (e.g. 50 ms of 300 ms)
  await saveFrame('2-sliding.png');
  await tester.pumpAndSettle();
  await saveFrame('3-after.png');
  ```

- Inject fixed clocks/timestamps, seeded randomness, and deterministic fake repositories so rerenders only change when UI code changes.
- Turn off `debugShowCheckedModeBanner` and dismiss incidental focus, tooltips, or SnackBars before capture unless specifically previewing them.

## 7. Opt-In `PREVIEW_DIR` Pattern (One Test for CI + Visual Review)

Gate disk writes behind an environment variable so the same widget test doubles as a fast CI layout/geometry regression test (no PNG output when skipped) and an on-demand visual renderer when requested:

```dart
final rawPreviewDir = Platform.environment['PREVIEW_DIR'];
final outputDir = switch (rawPreviewDir?.toLowerCase()) {
  'none' || 'off' => null,
  null || '' => 'previews', // or return null to skip by default in CI
  _ => rawPreviewDir,
};
```

For reusable app test suites, default unset `PREVIEW_DIR` to `null` (so `flutter test` stays silent in CI) and run `PREVIEW_DIR=previews/history/feature/screen/run-01 flutter test --no-pub test/my_preview_test.dart` when capturing visuals. See [`example/test/preview_harness.dart`](../example/test/preview_harness.dart) for a complete implementation.

## 8. Overflow Tripwires & Side-by-Side Comparison Strips

- Assert `expect(tester.takeException(), isNull);` right before calling `toImage()`. Flutter records `RenderFlex overflowed` and layout errors via `FlutterError`, so skipping this check lets broken frames masquerade as passing tests.
- Run one `testWidgets` per `(brightness, inset, state)` tuple: Flutter only reports an overflow once per `RenderObject`, so separate tests isolate failures cleanly.
- Keep raw single-variant PNGs inside `previews/history/` for provenance and future comparison. Optionally stitch light/dark or before/after PNGs into a single side-by-side strip (for human handoff or docs) outside the individual variant files.

## 9. Small Copies & Change Reports (Fewer Pictures to Open)

[`capturePreview()`](../example/test/preview_harness.dart) already does both of these. To add them to a project's own harness:

- **Small copy:** from the same `RepaintBoundary`, also save `boundary.toImage(pixelRatio: 1)` as `small/<same name>.png`. At native DPR the boundary is still measured in logical pixels, so `1` is right there too.
- **Change report:** read the earlier PNG *before* overwriting it, decode it with `ui.instantiateImageCodec`, and compare `toByteData()` pixels with the new image. Print whether it is new, unchanged, or changed, and the changed range in logical pixels. `_describeChange` in the example harness can be copied as is.

```bash
# Compare with the last render (default)
flutter test --no-pub test/preview_test.dart

# Compare with an approved run
PREVIEW_BASELINE=previews/history/order/checkout/run-01 flutter test --no-pub test/preview_test.dart
```

The comparison is exact, so it needs deterministic data (section 6). A Flutter upgrade or a different machine can change antialiasing and mark every picture as changed; look at them once and capture a new baseline.

For Claude models, an image costs `⌈width / 28⌉ × ⌈height / 28⌉` tokens up to a per-model cap: 1,708 for `780 × 1688` and 434 for `390 × 844`. Other models count differently, but smaller pictures generally cost less or the same.
