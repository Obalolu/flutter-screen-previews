# flutter-screen-previews

**Real pictures of your Flutter screens while an AI agent builds them. No emulator, no phone, no mockups.**

An Agent Skill: a `SKILL.md` (with compact reference guides and a runnable example) that teaches a coding agent to render your actual widgets inside `flutter test`, save them as PNGs, inspect them, fix what's wrong, and only then show you.

![The example app's order screen in light and dark, rendered by a widget test](docs/order.png)

That picture came out of `flutter test`. The code is in [`example/`](example/).

## Why

An agent that can't see its own work will tell you a screen is done when the button is off the bottom. The usual fixes are slow (boot an emulator) or dishonest (draw an HTML version of the screen and show you that).

Flutter can already paint a widget to an image in a test. The hard part is everything around it: fonts that turn into boxes, shadows that turn into solid blocks, images that haven't decoded yet, `google_fonts` silently failing offline, and safe areas that only go wrong on a real phone. This skill covers those.

## What the agent does with it

- **Renders the real screen**, with your theme, fonts, icons, providers, and deterministic sample data — `390 × 844` at `2×` unless you ask for something else.
- **Renders only the themes your app has.** Light and dark if you ship both. If you ship one, it renders that one and doesn't invent the other.
- **Uses a fast inner loop while iterating**, then looks at the PNG before you do and fixes clipping, overflow, missing letters/diacritics, and bad contrast.
- **Doesn't open pictures it doesn't need.** Every picture an agent looks at costs tokens. It starts with a small copy (about a quarter of the tokens on Claude), opens the full-size one for fine detail, and skips screens that haven't changed since it last looked or since you approved them.
- **Checks top and bottom safe areas**, testing both zero insets and a notched iPhone (`top: 59`, `bottom: 34`) so headers clear the Dynamic Island and buttons don't float too high above the home indicator.
- **Stresses layout and overlays**, including narrow `320px` viewports at `1.5×` text scale and full-app `RepaintBoundary` captures so modal bottom sheets and dialogs show up.
- **Remembers across sessions.** Final reviewed renders live in `previews/history/` with source hashes and notes in `REVIEW.md`. Your approvals and corrections go in `previews/DECISIONS.md`, and reusable widgets in `previews/COMPONENTS.md`.
- **Says what a preview can't prove.** It shows how Flutter widgets look. It isn't a test of native platform views or a real device.

## Install

Using the open skills CLI:

```bash
npx skills add Obalolu/flutter-screen-previews
```

**Google Antigravity:** Upload this repository folder under **Plugins → Skills → Add Skill** (or **Customizations → Skills**), or clone it into `.agents/skills/flutter-screen-previews/` (per project) or `~/.gemini/config/skills/flutter-screen-previews/` (global).

**Claude Code (global):**

```bash
git clone https://github.com/Obalolu/flutter-screen-previews.git ~/.claude/skills/flutter-screen-previews
```

**Claude Code (single project, run from the project root):**

```bash
git clone https://github.com/Obalolu/flutter-screen-previews.git .claude/skills/flutter-screen-previews
```

Other agents that read `SKILL.md` files: clone it into their skills folder, typically `.agents/skills/`.

## Use

Ask for UI work as you normally would, or name the skill:

> Use flutter-screen-previews to show me the checkout screen, light and dark.

To have it run without reminders, ask your agent once per project:

> Set up flutter-screen-previews in this project.

It adds one line to your `CLAUDE.md` or `AGENTS.md`, and tells you which file it changed:

```markdown
Use the flutter-screen-previews skill for visible UI changes. Show me fresh PNGs before calling a screen done.
```

## Try the example

You need Flutter with Dart 3.8 or newer.

```bash
cd example
flutter pub get
flutter test test/preview_test.dart
```

Six PNGs appear in `example/previews/`:
- light and dark, each with zero insets (`top0-bottom0`) and iPhone insets (`top59-bottom34`)
- narrow `320 × 844` at `1.5×` accessibility text scale
- the modal order-summary bottom sheet with iOS platform styling

Set `PREVIEW_DIR=none` to run the same geometry and overflow checks in CI without writing PNGs:

```bash
PREVIEW_DIR=none flutter test test/preview_test.dart
```

Each run also saves small copies in `example/previews/small/` and prints which pictures changed since the last run, and where. To compare with an approved run instead, point `PREVIEW_BASELINE` at its folder.

[`preview_harness.dart`](example/test/preview_harness.dart) is a zero-dependency helper you can copy straight into your own project.

## If a render looks wrong

| You see | Why | What to do |
| --- | --- | --- |
| Boxes instead of letters or icons | Tests use the placeholder font (`FlutterTest`, formerly `Ahem`) | Load `FontManifest.json`, `Roboto`, and `MaterialIcons` with `FontLoader` |
| Solid blocks where shadows should be | `flutter_test` disables shadows by default | Set `debugDisableShadows = false` before the first pump, and restore in `finally` |
| Empty images | Decoding needs real time | Call `precacheImage` inside `tester.runAsync` and pump a frame |
| A test that never settles | Something animates forever | Pump a fixed duration instead of `pumpAndSettle` |
| A header under the status bar / Dynamic Island | Top inset was `0` in tests | Test `FakeViewPadding(top: 59, bottom: 34)` and verify with `tester.getRect` |
| A button that's fine here and too high on an iPhone | The inset was added to the gap | Use `SafeArea(top: false, minimum: ...)` and test `bottom: 34` |
| Network images or `google_fonts` silently missing | `flutter_test` returns HTTP 400 for all outbound calls | Bundle local assets/fonts, set `GoogleFonts.config.allowRuntimeFetching = false`, and register synthetic `Family_weight` names |
| Wrong platform styling or boxes on iOS text | Test defaults to Android and lacks `CupertinoSystemText` / `CupertinoSystemDisplay` / `.SF Pro Text` | Set `debugDefaultTargetPlatformOverride = TargetPlatform.iOS` (reset to `null` in `finally`) and map those aliases to `Roboto` in `FontLoader` |

## What it can't show

Platform views (maps, WebViews, camera, native PDF views), native dialogs, real performance, Impeller GPU quirks, and anything a plugin draws itself. For a running Android app without an emulator, see [flutter-ghost-device](https://github.com/Obalolu/flutter-ghost-device).

## What's here

```text
SKILL.md                        core workflow and capture recipe the agent reads
references/harness-recipes.md   deep recipes for fonts, images, insets, motion, PREVIEW_DIR, and change reports
references/visual-memory.md     INDEX/REVIEW/COMPONENTS/DECISIONS templates and git hygiene
example/                        zero-dependency app with reusable preview_harness.dart
  test/preview_harness.dart     copy-pasteable font loader, capture helper, and geometry checks
  test/preview_test.dart        6-case suite (light/dark, insets, 320px 1.5x text, modal sheet)
docs/                           the picture above
LICENSE                         MIT
```

## Contributing

Issues and pull requests are welcome, especially for a way a render lied to you. Please include the smallest widget that shows it.

## License

[MIT](LICENSE)
