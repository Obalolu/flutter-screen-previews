# flutter-screen-previews

**Real pictures of your Flutter screens while an AI agent builds them. No emulator, no phone, no mockups.**

An Agent Skill: a `SKILL.md` that teaches a coding agent to render your actual widgets inside `flutter test`, save them as PNGs, look at them, fix what's wrong and only then show you.

![The example app's order screen in light and dark, rendered by a widget test](docs/order.png)

That picture came out of `flutter test`. The code is in [`example/`](example/).

## Why

An agent that can't see its own work will tell you a screen is done when the button is off the bottom. The usual fixes are slow (boot an emulator) or dishonest (draw an HTML version of the screen and show you that).

Flutter can already paint a widget to an image in a test. The hard part is everything around it: fonts that turn into boxes, shadows that turn into solid blocks, images that haven't decoded yet, and safe areas that only go wrong on a real phone. This skill covers those.

## What the agent does with it

- **Renders the real screen**, with your theme, fonts, icons and providers, and made-up data. 390 × 844 at 2× unless you ask for something else.
- **Looks at the PNG before you do** and fixes clipping, overflow, missing letters and bad contrast.
- **Checks the bottom of the screen twice**, with a 34 point inset and with none, so buttons don't float too high on newer iPhones.
- **Remembers.** Renders are kept in `previews/history/` with notes on what they show and which code made them. Your approvals and corrections go in `previews/DECISIONS.md`, and reusable parts in `previews/COMPONENTS.md`, so the next screen matches the last one.
- **Says what a preview can't prove.** It shows how widgets look. It isn't a test of a real device.

## Install

The skill is one file, so installing it means putting this folder where your agent looks for skills.

Claude Code, for all your projects:

```bash
git clone https://github.com/Obalolu/flutter-screen-previews.git ~/.claude/skills/flutter-screen-previews
```

Claude Code, for one project (run it from the project's root):

```bash
git clone https://github.com/Obalolu/flutter-screen-previews.git .claude/skills/flutter-screen-previews
```

Other agents that read `SKILL.md` files: clone it into their skills folder, often `.agents/skills/`.

## Use

Ask for UI work as you normally would, or name it:

> Use flutter-screen-previews to show me the checkout screen, light and dark.

To have it run every time, add this to your `CLAUDE.md` or `AGENTS.md`:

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

Four PNGs appear in `example/previews/`: light and dark, each with and without the bottom inset. [`preview_test.dart`](example/test/preview_test.dart) is short enough to copy into your own project.

## If a render looks wrong

| You see | Why | What to do |
| --- | --- | --- |
| Boxes instead of letters or icons | Tests don't load fonts | Load each family with `FontLoader`, including `MaterialIcons` |
| Solid blocks where shadows should be | Tests replace shadows | Set `debugDisableShadows = false` before the first pump, and put it back after |
| Empty images | Decoding needs real time | Call `precacheImage` inside `tester.runAsync` |
| A test that never settles | Something animates forever | Pump a fixed amount of time instead of `pumpAndSettle` |
| A button that's fine here and too high on an iPhone | The inset was added to the gap | Use `SafeArea(minimum: ...)` and render with a 34 point inset |

## What it can't show

Platform views (maps, web views, camera), native dialogs, real performance and anything a plugin draws itself. For a running Android app without an emulator, see [flutter-ghost-device](https://github.com/Obalolu/flutter-ghost-device).

## What's here

```text
SKILL.md    what the agent reads
example/    a one-screen app and the test that renders it
docs/       the picture above
LICENSE     MIT
```

## Contributing

Issues and pull requests are welcome, especially for a way a render lied to you. Please include the smallest widget that shows it.

## License

[MIT](LICENSE)
