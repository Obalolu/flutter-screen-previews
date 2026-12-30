# Project Visual Memory

Keep rendered UI consistent across sessions without relying on an agent's short-term memory. Store approved references, component mappings, user decisions, and freshness metadata locally under the project's `previews/` folder.

## Locating `previews/`

1. Follow existing project conventions first.
2. Reuse an existing repository or package `previews/` folder.
3. Otherwise default to `<flutter-package>/previews/`.
4. Keep references scoped to the current project.

## Before Editing UI

1. Search `previews/INDEX.md`, `previews/history/` notes, and PNG filenames by feature, state, and UI pattern.
2. Search `previews/COMPONENTS.md` and source code by role (shared widgets, theme extensions, equivalent screens). Inspect the closest rendered example and its implementation. Prefer an existing component with the same behavior and accessibility, respecting private feature boundaries. Treat visual similarity as a lead, not proof of shared code.
3. Consult `previews/DECISIONS.md` before choosing styles.
4. Open the closest **one to three** PNGs, including comparable screens from other features. Prefer explicitly approved references. Start with the `small/` copy when there is one, and open the full-size PNG for fine detail.
5. Check source freshness (see below). Follow the latest user directions and design specs over older captures.
6. When revising an existing screen with no usable current reference, capture its current state before editing when practical.

Compare hierarchy, typography, spacing, controls, radii, elevation, colors, action placement, and interaction states against references. Preserve intentional differences and avoid claiming exact pixel measurements from a screenshot alone—verify suspicious differences against layout bounds and theme values.

## Folder & File Structure

```text
previews/
├── INDEX.md
├── COMPONENTS.md
├── DECISIONS.md
└── history/
    └── <feature>/
        └── <screen>/
            └── run-<unique>/
                ├── <state>-<theme>-<viewport>-top<T>-bottom<B>.png
                ├── small/  (1× copies, same filenames)
                └── REVIEW.md
```

- Save each reviewed render in a **unique** `history/<feature>/<screen>/<run>/` directory (for example using `Directory.createTemp('run-')` or a UTC timestamp). Keep previous versions intact.
- Name PNGs descriptively with state, theme, viewport, and insets (for example `populated-light-390x844-top59-bottom34.png`).
- Before updating shared index files (`INDEX.md`, `COMPONENTS.md`, `DECISIONS.md`), **reread them** and preserve concurrent edits.
- Check that all relative links resolve.

## Freshness & Provenance

Before reusing a capture as current-state evidence:

1. In `REVIEW.md`, record the Git commit and source fingerprints for the widget, relevant shared styles/theme files, assets, and fixture (when available).
2. Hash each relative path at capture time using `git hash-object <path>`, or SHA-256 outside Git.
3. Keep a reproducible fixture description if removing a temporary test file.
4. Compare current hashes before reuse:
   - Inputs changed → mark the reference **stale**.
   - Missing provenance → treat freshness as **unknown**.
   - Recapture before using stale or unknown images as current-state evidence.
   - Keep **approved** historical references available for design intent even after source changes.

## Status Labels & Approvals

- Only mark a version **approved** after **explicit** user approval.
- Otherwise label it **unreviewed**. Never infer approval from silence.
- Record requested corrections on **rejected** versions so future agents skip them as style examples.
- When a user changes guidance, append a new entry and link to the superseded entry.

## Templates

### `history/<feature>/<screen>/<run>/REVIEW.md`

```markdown
# <Feature> — <Screen> (`<run-id>`)

- **Status:** unreviewed | approved | rejected
- **Date (UTC):** YYYY-MM-DDTHH:MM:SSZ
- **Source widget:** [`WidgetName`](../../../../lib/path/to/screen.dart)
- **Git revision:** `<commit-sha>` (plus summary of local edits, or `clean`)
- **Scale / Viewport / Insets:** 2×, 390×844 logical px, top 0 / bottom 0 and top 59 / bottom 34
- **Themes / Locale / Text scale:** the themes the app ships (for example light & dark, or light only), `en`, 1.0 (note narrow or large-text checks)
- **Fixture:** deterministic description (or link to kept helper)
- **Component tags:** `primary-cta`, `book-card`, `bottom-sheet`
- **References compared:** [baseline](../run-prev/REVIEW.md)
- **Decisions applied:** [DECISIONS.md](../../../../previews/DECISIONS.md#heading)

## Inputs (for freshness check)

| Relative path | Hash (`git hash-object` or SHA-256) |
| --- | --- |
| `lib/path/to/screen.dart` | `<hash>` |
| `lib/theme/app_theme.dart` | `<hash>` |

## Variants

- [populated-light-390x844-top59-bottom34.png](populated-light-390x844-top59-bottom34.png)
- [populated-dark-390x844-top59-bottom34.png](populated-dark-390x844-top59-bottom34.png)

## Notes & Known Limitations

- Sample data disclosures, native/platform views not rendered headlessly, or requested corrections if rejected.
```

### `previews/INDEX.md`

Append a relative link for each reviewed run, preserving existing entries:

```markdown
# Preview Index

| Date (UTC) | Feature / Screen | Status | Variants | Notes |
| --- | --- | --- | --- | --- |
| YYYY-MM-DD | [feature / screen](history/feature/screen/run-xxx/REVIEW.md) | unreviewed | light/dark, top 0/59, bottom 0/34 | Initial capture |
```

### `previews/COMPONENTS.md`

Create on first use and keep compact (no duplicate rows). Link the latest **approved** example separately from **unreviewed** candidates:

```markdown
# Components

| Role | Widget symbol | Source | Approved reference | Unreviewed candidate | Context / exceptions |
| --- | --- | --- | --- | --- | --- |
| Primary bottom CTA | `PrimaryButton` | [primary_button.dart](../lib/widgets/primary_button.dart) | — | [run-xxx](history/order/checkout/run-xxx/populated-light-390x844-top59-bottom34.png) | Uses `SafeArea(top: false, minimum: 16)` |
```

### `previews/DECISIONS.md`

Append dated, scoped user decisions. Distinguish **approval**, **correction**, and **proposal**:

```markdown
# Design Decisions

## YYYY-MM-DD — <Short scoped title>

- **Type:** approval | correction | proposal
- **Affected pattern:** `<component or screen>`
- **Change:** <requested change or confirmed pattern>
- **Reason:** <user-supplied reason, if any>
- **References:** [run-xxx](history/feature/screen/run-xxx/REVIEW.md)
- **Supersedes:** <link to older entry, or none>
```

## Before / After & State Coverage

- **Revisions:** reuse a verified current baseline or capture the original before editing, then capture the corrected version under identical viewport, inset, theme, locale, text scale, state, and filename. Set `PREVIEW_BASELINE` to the earlier run's folder so the harness reports which variants changed and where. Show the main before/after pair together with concise differences. If an original is unavailable, say so explicitly.
- **New screens:** show the final state and cite the closest reference.
- **States to exercise:** populated, loading, empty, error, disabled, selected, and retry where affected. Check every theme the app ships, and don't add one it doesn't have. Stress variable content with realistic long names, localized prices, long translations, and increased text scale on a narrow viewport. Record exactly which variants were rendered and link secondary images.

## Privacy & Git Hygiene

- Keep sample data anonymous (no real names, emails, tokens, or account IDs).
- Keep preview storage local unless the user explicitly asks to commit or share it.
- Check `.gitignore` before leaving scratch PNGs under `previews/`. Suggest ignoring `previews/` (or keeping only curated, explicitly approved references) so local review renders aren't accidentally pushed to a public repository.
