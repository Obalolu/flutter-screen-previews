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

/// Renders [app] inside a full-app [RepaintBoundary], verifies layout/shadows,
/// and saves a PNG under `PREVIEW_DIR` (defaults to `previews/`; set
/// `PREVIEW_DIR=none` for geometry-only CI runs).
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

    final savedPath = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: scale);
      try {
        expect(image.width, (viewport.width * scale).ceil());
        expect(image.height, (viewport.height * scale).ceil());
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$outputDir/$fileName');
        await file.create(recursive: true);
        await file.writeAsBytes(
          png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
        );
        return file.path;
      } finally {
        image.dispose();
      }
    });

    if (savedPath != null) {
      debugPrint('Preview: $savedPath');
    }
    return savedPath;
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
