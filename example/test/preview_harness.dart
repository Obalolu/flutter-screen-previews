import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Logical-pixel safe-area and software-keyboard insets for preview captures.
class PreviewInsets {
  const PreviewInsets({
    required this.top,
    required this.bottom,
    this.left = 0,
    this.right = 0,
    this.keyboard = 0,
  });

  /// Edge-to-edge screen with no system bars or gesture indicator.
  static const zero = PreviewInsets(top: 0, bottom: 0);

  /// iPhone with Dynamic Island and home indicator (logical pixels).
  static const iphone = PreviewInsets(top: 59, bottom: 34);

  /// Android phone with status bar and gesture navigation pill.
  static const androidGesture = PreviewInsets(top: 24, bottom: 24);

  final double left;
  final double top;
  final double right;
  final double bottom;
  final double keyboard;

  /// Hardware safe-area padding; unaffected when the keyboard opens.
  FakeViewPadding get viewPadding => FakeViewPadding(
    left: left,
    top: top,
    right: right,
    bottom: bottom,
  );

  /// Effective padding; bottom shrinks to 0 when the keyboard covers it.
  FakeViewPadding get padding => FakeViewPadding(
    left: left,
    top: top,
    right: right,
    bottom: keyboard > bottom ? 0 : bottom - keyboard,
  );

  /// Obscured area reported for the soft keyboard.
  FakeViewPadding get viewInsets => FakeViewPadding(bottom: keyboard);

  /// Short filename fragment describing these insets.
  String get label => keyboard > 0
      ? 'top${top.round()}-bottom${bottom.round()}-kb${keyboard.round()}'
      : 'top${top.round()}-bottom${bottom.round()}';
}

Directory _resolveMaterialFontsDir() {
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    final dir = Directory('$envRoot/bin/cache/artifacts/material_fonts');
    if (dir.existsSync()) return dir;
  }

  // Fallback when a wrapper or IDE strips FLUTTER_ROOT from the environment.
  var current = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    final candidate = Directory(
      '${current.path}/bin/cache/artifacts/material_fonts',
    );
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

/// Loads declared fonts from `FontManifest.json`, any [extraAssetFonts] (such
/// as synthetic `google_fonts` weight families), and SDK `Roboto`,
/// `.SF Pro Text`, and `MaterialIcons` fallbacks.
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
          // Skip assets unavailable in tests; SDK fallbacks load below.
        }
      }
      if (added > 0) {
        await loader.load();
        loadedFamilies.add(family);
      }
    }
  } catch (_) {
    // Minimal packages may lack FontManifest.json; fall back to SDK fonts.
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
  // Map platform default font names to SDK Roboto so TargetPlatform overrides
  // (especially iOS's CupertinoSystem* and older .SF Pro* names) never render
  // placeholder blocks in headless widget tests.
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

String? _resolvePreviewDir() {
  final raw = Platform.environment['PREVIEW_DIR'];
  return switch (raw?.toLowerCase()) {
    'none' || 'off' => null,
    null || '' => 'previews',
    _ => raw,
  };
}

/// The earlier render to compare with: the same file name in
/// `PREVIEW_BASELINE` when that is set, otherwise the file about to be replaced.
({File file, String label}) _resolveBaseline(String outputDir, String fileName) {
  final dir = Platform.environment['PREVIEW_BASELINE'];
  if (dir != null && dir.isNotEmpty) {
    if (!Directory(dir).existsSync()) {
      throw StateError('PREVIEW_BASELINE does not exist: $dir');
    }
    return (file: File('$dir/$fileName'), label: 'baseline');
  }
  return (file: File('$outputDir/$fileName'), label: 'last render');
}

/// Compares decoded pixels and says what changed, in logical pixels, so the
/// agent knows whether a picture needs opening and where to look.
Future<String> _describeChange(
  Uint8List? beforePng,
  ui.Image after,
  double scale,
  String label,
) async {
  if (beforePng == null) return 'new, nothing in $label to compare';

  final codec = await ui.instantiateImageCodec(beforePng);
  final before = (await codec.getNextFrame()).image;
  try {
    if (before.width != after.width || before.height != after.height) {
      return 'changed size since $label';
    }
    final a = (await before.toByteData())!.buffer.asUint32List();
    final b = (await after.toByteData())!.buffer.asUint32List();
    var changed = 0;
    var left = after.width, top = after.height, right = 0, bottom = 0;
    for (var i = 0; i < b.length; i++) {
      if (a[i] == b[i]) continue;
      changed++;
      final x = i % after.width, y = i ~/ after.width;
      if (x < left) left = x;
      if (x >= right) right = x + 1;
      if (y < top) top = y;
      if (y >= bottom) bottom = y + 1;
    }
    if (changed == 0) return 'unchanged since $label';
    final percent = (changed * 100 / b.length).toStringAsFixed(2);
    String px(int value) => (value / scale).round().toString();
    return 'changed $percent% since $label, '
        'x ${px(left)}-${px(right)}, y ${px(top)}-${px(bottom)}';
  } finally {
    before.dispose();
    codec.dispose();
  }
}

/// Renders [app] inside a full-app [RepaintBoundary], verifies layout/shadows,
/// and saves a PNG under `PREVIEW_DIR` (defaults to `previews/`; set
/// `PREVIEW_DIR=none` for geometry-only CI runs).
///
/// Also saves a 1x copy under `small/` for a cheap first look, and prints
/// whether the picture changed since the last render, or since the same file in
/// `PREVIEW_BASELINE` (for example an approved run).
Future<String?> capturePreview(
  WidgetTester tester, {
  required Widget app,
  required String fileName,
  Size viewport = const Size(390, 844),
  double scale = 2.0,
  Brightness brightness = Brightness.light,
  PreviewInsets insets = PreviewInsets.zero,
  double textScaleFactor = 1.0,
  List<Locale>? locales,
  TargetPlatform? platform,
  Future<void> Function(WidgetTester tester)? interact,
  bool settle = true,
  Duration pumpDuration = const Duration(milliseconds: 300),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = viewport;
  tester.view.viewPadding = insets.viewPadding;
  tester.view.padding = insets.padding;
  if (insets.keyboard > 0) {
    tester.view.viewInsets = insets.viewInsets;
  }
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  tester.platformDispatcher.textScaleFactorTestValue = textScaleFactor;
  if (locales != null) {
    tester.platformDispatcher.localesTestValue = locales;
  }

  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (locales != null) {
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }

  final previousShadows = debugDisableShadows;
  final previousPlatform = debugDefaultTargetPlatformOverride;
  debugDisableShadows = false;
  if (platform != null) {
    debugDefaultTargetPlatformOverride = platform;
  }

  try {
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: app));
    if (settle) {
      await tester.pumpAndSettle(
        const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 5),
      );
    } else {
      await tester.pump();
      await tester.pump(pumpDuration);
    }

    if (interact != null) {
      await interact(tester);
    }

    expect(debugDisableShadows, isFalse, reason: 'shadows must be enabled');
    expect(tester.takeException(), isNull, reason: 'no runtime/overflow errors');

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    expect(boundary.size, viewport);

    final outputDir = _resolvePreviewDir();
    if (outputDir == null) return null;

    final saved = await tester.runAsync(() async {
      final baseline = _resolveBaseline(outputDir, fileName);
      // Read this first: it may be the file replaced below.
      final beforePng = baseline.file.existsSync()
          ? await baseline.file.readAsBytes()
          : null;
      Future<void> savePng(ui.Image image, File file) async {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await file.create(recursive: true);
        await file.writeAsBytes(
          png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
        );
      }

      final image = await boundary.toImage(pixelRatio: scale);
      try {
        expect(image.width, (viewport.width * scale).ceil());
        expect(image.height, (viewport.height * scale).ceil());
        final change = await _describeChange(
          beforePng,
          image,
          scale,
          baseline.label,
        );
        final file = File('$outputDir/$fileName');
        await savePng(image, file);

        final small = await boundary.toImage();
        try {
          await savePng(small, File('$outputDir/small/$fileName'));
        } finally {
          small.dispose();
        }
        return (path: file.path, change: change);
      } finally {
        image.dispose();
      }
    });

    if (saved != null) {
      debugPrint('Preview: ${saved.path} (${saved.change})');
    }
    return saved?.path;
  } finally {
    debugDisableShadows = previousShadows;
    debugDefaultTargetPlatformOverride = previousPlatform;
  }
}

/// Asserts that [finder]'s top edge clears [insets.top].
void expectClearsTopInset(
  WidgetTester tester,
  Finder finder,
  PreviewInsets insets,
) {
  expect(
    tester.getRect(finder).top,
    greaterThanOrEqualTo(insets.top),
    reason: 'header must clear top safe-area inset (${insets.top})',
  );
}

/// Asserts that a bottom-anchored control uses `max(inset, designGap)`, not both.
void expectBottomGap(
  WidgetTester tester,
  Finder finder, {
  required Size viewport,
  required PreviewInsets insets,
  required double designGap,
}) {
  final effectiveInset = insets.keyboard > 0 ? 0.0 : insets.bottom;
  final expected = effectiveInset > designGap ? effectiveInset : designGap;
  final actual = viewport.height - tester.getRect(finder).bottom;
  expect(
    actual,
    expected,
    reason: 'bottom inset counts toward the $designGap logical-pixel gap',
  );
}

/// Asserts that [finder] stays completely inside [viewport].
void expectWithinViewport(
  WidgetTester tester,
  Finder finder, {
  required Size viewport,
}) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(viewport.width));
  expect(rect.bottom, lessThanOrEqualTo(viewport.height));
}
