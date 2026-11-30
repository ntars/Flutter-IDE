[简体中文](README.md) | [English](README_EN.md)

# Flutter-IDE

**A visual interface tool for Flutter developers: drag widgets on a canvas and edit values in the property panel, and what is generated is standard Dart code in your project.**

Traditional builders lock the UI in a private format. Flutter-IDE treats source as the only artifact: the canvas is just a view of the code, which still compiles, reviews and survives after the IDE is gone.

![Status](https://img.shields.io/badge/status-usable-2e9b6b?style=flat-square)
[![Version](https://img.shields.io/badge/version-0.2.0-fb8500.svg?style=flat-square)](#)
[![GitHub license](https://img.shields.io/github/license/ntars/Flutter-IDE?style=flat-square)](./LICENSE)
[![Dart](https://img.shields.io/badge/Dart-3.14+-0175C2.svg?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-desktop-02569B.svg?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)

> **Not affiliated with or endorsed by Google.** `Flutter` is a trademark of Google; this project is unrelated to it. "Flutter-IDE" is only the repository's technical identifier, while the product name and trademark are registered separately (see [TRADEMARK.md](TRADEMARK.md)).

---

## 1. Name and Positioning

**Name**: Flutter-IDE (product name Fide). The repository keeps the technical identifier; product name and trademark are registered separately.

**One-line positioning**: a Flutter desktop IDE that binds canvas editing to readable source code — delete it and the project still runs `flutter run`.

**Repository description**: `Fide（Flutter-IDE）：面向 Flutter 开发者的可视化界面工具——画布拖拽控件、属性面板改值，生成项目中标准的 Dart 代码，删掉工具照样能编译。 | Fide: a visual editor for Flutter — drag widgets, edit values, get standard Dart source that compiles without the tool.`

**Topics** (20, English only): `ast` `code-generation` `code-first` `cross-platform` `dart` `design-tokens` `desktop-app` `developer-tools` `drag-and-drop` `flutter` `flutter-desktop` `gui-builder` `hot-reload` `ide` `layout-engine` `responsive-design` `source-first` `visual-editor` `visual-programming` `widget-editor`

| Item | Value |
|---|---|
| Version | 0.2.0 |
| Status | Usable: CLI validation/generation; desktop canvas + outline drag, panel edits, intent + delta save, VM selection/hot reload, macOS distribution |
| Repository | <https://github.com/ntars/Flutter-IDE> |
| License | Apache-2.0 / MIT (layered by directory) |

---

## 2. Overview

### 2.1 Background

Visual builders usually end at "generated code, no way back": the output is unreadable and unmaintainable, so the project is locked to the platform forever.

### 2.2 The problem

Make visual editing produce code **as if a person wrote it** — code that can be taken over, reviewed, and understood line by line in a `git diff`.

### 2.3 Approach

The single test of whether this project should exist:

> Delete Flutter-IDE: can the project still `flutter run` and still be taken over by someone else?

If yes, the project is valid. If not, it is another private-Schema platform. The repository therefore contains **no project structure that exists only inside the tool** — intent outlines, overlays and design tokens are all plain files in git.

### 2.4 Suitable for

- Teams that need a fast Flutter UI skeleton without being locked into a tool;
- Teams that want one source of truth for design tokens and breakpoints;
- Projects that need UI constraints checkable in CI (leaves own no layout, tokens must exist).

### 2.5 Not suitable for

| Not doing | Reason |
|---|---|
| Visual logic programming | Business flows, state management and request layers are hand-written Dart. Visual logic graphs cost more to maintain than code |
| Platform back end | No hosted database, auth or cloud functions. Binding a back end repeats the "generated code, no way back" failure |
| Runtime AI | No path that calls a model while a page is open. AI acts at generation time only; output goes into git |
| Full automation | Information-architecture migration and density tiers must be declared by a person. The more automation, the more silent the errors |

### 2.6 Strengths and limitations

| Strength | Evidence |
|---|---|
| No private Schema | Intent, overlay and tokens are plain files; deleting the tool does not affect builds |
| Core separated from UI | `ide_core` has no Flutter dependency, so `dart test` and CI work |
| One change, one diff | The overlay is flattened to a single `nodeId/breakpoint/path` key |
| Deterministic output | No runtime AI; the same input generates the same result twice |

| Limitation | Scope | Mitigation |
|---|---|---|
| No embedded canvas | The IDE shows a source-derived preview; selection uses VM Service | Explicitly labelled "source preview - VM not connected" instead of pretending to show runtime pixels |
| Desktop only | No web or mobile IDE | Generated projects are cross-platform; only the tool is desktop |
| Three block types | text / button / card | Third parties can write blocks against `material_sdk` |
| No performance data | Not benchmarked | Benchmarks are on the roadmap; no estimates given |

---

## 3. Core Features

| Feature | Trigger | Result |
|---|---|---|
| Canvas preview and drag | Switch breakpoint chips, drag nodes into containers, add blocks | Scaled projection of real nodes (clearly not a runtime screenshot); drag edits children order and saves to intent YAML |
| Property editing | Change a value in the property panel | Writes an overlay delta keyed by `nodeId/breakpoint/path` |
| Intent validation | Save, or `fide validate` in CI | Five hard rules: leaves own no layout, `foldTo` required, unique id, priority range, token exists |
| Block inspection | `fide blocks` | Lists the block library and parses seven property types from `spec.yaml` |
| Code generation | codegen (signature stage) | `output = base + delta`, keeping both sides of a conflict |
| Sync metrics | Open the sync panel | Counts auto / patch / orphan |
| Desktop editing loop | Edit in properties, arbitrate conflicts, save in toolbar | Writes `design/deltas/<page>.delta.yaml`, reloads on next open |
| Point-and-click | Click a widget in the running app | Prefers `creationLocation`; writes back via `Semantics(identifier:)` |

---

## 4. Core Characteristics

### 4.1 Source is the only source of truth

Designer, property panel and canvas are views over source code, never owners of it. Any tool state can be rebuilt from disk.

### 4.2 Intent is a first-class citizen

A widget says "what I am, how important I am, where I go on narrow screens", never "which row and column I sit in". Containers own layout; leaves own identity.

### 4.3 Decide at generation time, never at runtime

Human declares intent → generator produces layout → validator and golden tests gate it → human reviews the diff → commit. Zero runtime AI, purely static, fully reproducible.

### 4.4 Dual anchors

`creationLocation` is precise but absent in release builds; `Semantics(identifier:)` is a stable string written into source and survives refactors. One is for selecting, the other for writing back.

### 4.5 Three sync states

Most tools offer "synced / detached". This one needs three: auto (follows base), patch (manual override), orphan (source widget deleted, awaiting action).

---

## 5. Design Details and Engineering Trade-offs

```text
┌──────────────────────────────────────────────┐
│  ide_app (Flutter desktop shell)             │
│  ├─ canvas         ├─ outline panel          │
│  ├─ properties     ├─ conflict arbitration   │
│  └─ sync ratio                               │
├──────────────────────────────────────────────┤
│  ide_core (pure Dart, runnable from CLI)     │
│  ├─ project_model   intent / delta / tokens  │
│  ├─ codegen         intent+delta → Dart      │
│  ├─ ast_writer      analyzer + range writes  │
│  ├─ vm_bridge       VM Service select/reload │
│  ├─ validator       five hard rules          │
│  └─ metrics         auto / patch / orphan    │
├──────────────────────────────────────────────┤
│  material_sdk (block protocol) + design      │
├──────────────────────────────────────────────┤
│  cli (CI entry point)                        │
└──────────────────────────────────────────────┘
```

**Why base + delta instead of a fork.** `output = base + delta` makes "synced" the default behaviour, so only real conflicts need a human — and the conflict panel must show both sides rather than force a blind choice.

**Why the formatter version is pinned.** `dart_style` 3.7's tall style is incompatible with 2.x, so the same code diffs at whole-file level across versions. Beyond three formatting rules, the formatter version must be pinned in the lock file or CI and local machines overwrite each other.

**Why the UI layer has a single exit.** Flutter 3.50 marks `package:flutter/material.dart` as deprecated in favour of `package:material_ui`. The skeleton keeps the former (all ecosystem docs are written against it) but every UI file imports from `packages/ide_app/lib/app/ui.dart`, so switching is a one-line export change. The deprecation warning is deliberately not suppressed.

**Why breakpoints only read container width.** `classify()` takes `LayoutBuilder`'s `constraints.maxWidth`, not the screen width. A widget only cares how wide its slot is, so moving it to a sidebar works automatically. The parameter is named `containerWidth`; no alias for screen width is offered.

**Why the core has no Flutter dependency.** The core can run `dart test`, run in CI, and survive a desktop crash. `packages/cli/` proves it by performing validation and block inspection independently.

---

## 6. Technology Stack and Dependencies

| Layer | Technology | Version constraint |
|---|---|---|
| Language | Dart | ^3.14.0 (local and CI baseline) |
| Workspace | Dart pub workspaces | One `pubspec.lock`, one `dart pub get` |
| UI | Flutter desktop | Provided by the SDK |
| Parsing and write-back | `package:analyzer` | Constrained by the Dart SDK |
| Selection and hot reload | VM Service | Constrained by the Flutter SDK |
| Tests | `dart test` / golden tests | Constrained by the SDK |

Melos is deliberately not used: four packages need no release scripting. Full third-party disclosure is in [NOTICE](NOTICE).

---

## 7. Installation and Deployment

### 7.1 Requirements

| Item | Requirement |
|---|---|
| Flutter SDK | 3.50.0 (Dart 3.14+; workspace lockstep) |
| OS | macOS / Windows / Linux |
| Required for desktop builds | Xcode (macOS builds; if `xcode-select` points to Command Line Tools, set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`), Visual Studio (Windows builds) |

### 7.2 Install

```sh
git clone https://github.com/ntars/Flutter-IDE.git
cd Flutter-IDE
dart pub get
```

### 7.3 Verify

```sh
dart run packages/cli/bin/fide.dart validate --project templates/starter_app --blocks blocks
dart run packages/cli/bin/fide.dart build --project templates/starter_app --blocks blocks --check
```

Exit code `0` means the environment is ready. `--check` verifies byte-for-byte determinism and runs a syntax pre-flight on the generated Dart source; `70` means unstable output or a syntax error, with no file written.

### 7.4 Upgrade and uninstall

Upgrade: `git pull && dart pub get`. Uninstall: delete the directory — nothing is installed system-wide and no global command is registered.

### 7.5 Release package

```sh
./scripts/release_macos.sh   # produces dist/Fide-<version>-macos.{zip,dmg}
```

Installation, upgrade, uninstall and rollback guarantees: [docs/release.md](docs/release.md). Acceptance checklist: [docs/acceptance.md](docs/acceptance.md).

### 7.6 Containerisation

A desktop IDE is not containerised; `packages/cli/` runs in any image with a Dart SDK for CI validation.

---

## 8. Quick Start

```sh
dart pub get

# Validate the intent outline of a template project
dart run packages/cli/bin/fide.dart validate --project templates/starter_app --blocks blocks

# List the block library
dart run packages/cli/bin/fide.dart blocks --project .

# Desktop shell (five panels backed by the template's real intent + delta)
cd packages/ide_app && flutter run -d macos
# Or pass an absolute project path from any directory:
flutter run -d macos -- /absolute/path/to/your_project
```

Exit codes (relied on by CI): `0` pass / `1` blocking errors / `2` project cannot open / `64` usage error / `70` unstable generation or syntax pre-flight failure.

Expected result: the desktop shell opens with five panels on real data. The toolbar opens projects, saves deltas and runs validation; the canvas shows a clearly labelled source-derived preview instead of a fake runtime screenshot.

---

## 9. Configuration

| Item | Location | Type | Default | Purpose |
|---|---|---|---|---|
| Design tokens | `design/lib/src/tokens.dart` | Dart constants | 47 entries | Colour, radius, spacing, weight |
| Breakpoints | `design/` (breakpoint table) | Dart constants | 4 tiers | Material 3 window size class |
| Block declarations | `blocks/<name>/spec.yaml` | YAML | — | Seven property types and defaults |
| Intent outline | `<project>/design/intents/*.intent.yaml` | YAML | — | Identity, priority, fold target |
| Overlay | `<project>/design/deltas/*.delta.yaml` | YAML | empty | Single-key deltas |

No runtime config file, no environment variables, no hot-update switch: everything is a plain file in git, and changing configuration is a commit.

---

## 10. API and Module Reference

| Package | Responsibility | Public entry |
|---|---|---|
| `packages/ide_core` | Intent model, codegen, AST write-back, validation, metrics | `FideCodegen.resolve`, five validator rules |
| `packages/material_sdk` | Block protocol and `spec.yaml` parsing | Seven property types |
| `packages/ide_app` | Flutter desktop shell with five panels | `packages/ide_app/lib/app/ui.dart` |
| `packages/cli` | CI entry, command `fide` | `validate` / `blocks` / `build` with `--check` |

CLI exit codes are in chapter 8; `build --check` verifies determinism and syntax before any file is written.

---

## 11. Repository Layout

```text
Flutter-IDE/
├── LICENSE               Apache-2.0 (core/SDK/blocks)
├── LICENSE-MIT           MIT (UI/templates/docs)
├── LICENSING.md          Routing table
├── NOTICE                Third parties + generated-code exemption
├── CONTRIBUTING.md       DCO
├── TRADEMARK.md          Brand usage rules
│
├── packages/
│   ├── ide_core/         Pure Dart core, no Flutter dependency
│   ├── ide_app/          Flutter desktop shell (five panels)
│   ├── material_sdk/     Block protocol
│   └── cli/              `fide` command line for CI
│
├── blocks/               Official blocks (text / button / card)
├── design/               Tokens + breakpoints (single source)
├── templates/            Templates (MIT): starter_app, admin_dashboard
└── docs/                 Contract documents
```

---

## 12. Performance

**Not benchmarked**, so no frame rates, generation timings or memory figures are given. Known facts at the current stage:

| Item | Status |
|---|---|
| Deterministic output | Same input, same output, verified by `build --check` and core tests |
| Validation cost | Static checks only, no rendering involved |
| Desktop shell | Five panels backed by the template’s real intent / delta |

Benchmarks are on the roadmap; before then any performance number would be speculation and is not documented.

---

## 13. Security and Privacy

- **Fully local**: no network access, no telemetry, no model endpoints. Zero runtime AI is a design constraint, not a setting.
- **No accounts**: no user identity is collected.
- **File access**: only the project directory the user opens, plus the workspace lock file.
- **Generated code ownership**: code produced with this tool belongs to the user and is not covered by this project's licence.
- **Reporting**: see [SECURITY.md](SECURITY.md).

---

## 14. Compatibility

| Item | Supported | Note |
|---|---|---|
| Dart | ^3.14.0 | One baseline for the workspace and all packages |
| Flutter | 3.32+ | `material.dart` is deprecated in 3.50; isolated behind a single export |
| OS | macOS / Windows / Linux | Desktop; macOS is the primary development environment |
| Web / mobile | No | Generated projects are cross-platform; the tool is desktop-only |
| Templates | `starter_app`, `admin_dashboard` | Bundled |

---

## 15. Known Issues and Limitations

### 15.1 Current implementation status

| Module | Status | Note |
|---|---|---|
| design (tokens + breakpoints) | Done | 47 tokens, 4 tiers; the validator checks token refs against them |
| material_sdk | Done | Seven property types; `spec.yaml` parsing implemented |
| ide_core validator | Done | Leaf layout ban / required foldTo / unique id / priority range / token exists |
| ide_core base+delta | Done | `FideCodegen.resolve`: delta wins, both values kept for the conflict panel |
| ide_core codegen | Done | Four breakpoints, recursive containers/leaves, official emitters, delta composition |
| ide_core ast_writer | Done | Recursive `Semantics(identifier:)` location, pre/post syntax check |
| ide_core vm_bridge | Done | Inspector selection events, runtime diagnostics and hot reload |
| cli | validate / blocks / build available | build writes output; --check verifies determinism and syntax (exit 70 on failure) |
| ide_app | Five panels + editing loop | Real intent/delta data; editable properties, conflict arbitration, save, validation, breakpoint-aware source preview; macOS Runner and widget tests |

### 15.2 Unimplemented features

| Feature | Why not yet | Status |
|---|---|---|
| Runtime canvas embedding | Requires native window or frame capture testing; current preview is source-derived and labelled | Unscheduled |
| Information-architecture migration | Must be human-declared, never inferred | Unscheduled |
| Benchmarks and full golden coverage | Needs representative golden fixtures | Planned |

No core link is marked "pending"; future enhancements are listed in the roadmap only.

### 15.3 23 static-analysis diagnostics outstanding

`dart analyze` currently reports **23** (2 warnings + 21 info) and CI is red because of it. Listed plainly, without softening:

| Category | Count | Location | Note |
|---|---|---|---|
| `unused_import` | 2 | `packages/cli/test/cli_golden_test.dart:10`, `packages/ide_core/test/debug_golden_test.dart:2-3` | Test files import `fide_core` / `fide_design` / `fide_material_sdk` without using them. **Only warnings make `dart analyze` exit 2**; info-level diagnostics do not — so this is what turns CI red, not the other 21 |
| `deprecated_member_use` | 7 | Five `ide_app` panels and `app_golden_test` | `package:flutter/material.dart` has been deprecated since Flutter 3.47 in favour of `package:material_ui/material_ui.dart`. An upstream migration, not a mistake in this project |
| `use_key_in_widget_constructors` | 6 | `debugger_panel` / `git_panel` / `lightbulb_panel` / `search_panel` / `terminal_panel` | Public widget constructors lack a named `key` parameter |
| `prefer_const_constructors` / `prefer_const_declarations` | 6 | `ide_core/test/core_test.dart`, `debug_golden_test.dart` | Constructors and variables that could be `const` |
| `no_leading_underscores_for_local_identifiers` | 1 | `core_test.dart:1201` | Local `_goldenIntent` carries an underscore prefix |
| `dangling_library_doc_comments` | 1 | `tools/sync_version.dart:1` | Library doc comment without a following `library` directive |

**Why the code has not been changed**: the seven `deprecated_member_use` entries need a dependency change and an import rewrite across five panels — a cross-package migration. The other sixteen are test-file and widget-signature style. All 23 are real under the default `dart analyze` strictness and none affect functional correctness, but they keep CI permanently red, and **a permanently red CI is the same as no CI**: on the day something actually breaks, nobody looks.

**Order of work**: delete the two `unused_import` lines first (one line each, CI goes green immediately), then clear the 6 + 6 + 2 info entries, then do the `material_ui` migration as its own round. When that is done, drop this section and the "`dart analyze` clean" line in chapter 16 together — that line was true when 0.2.0 was written; it is not true now.

---

## 16. Changelog

Follows Keep a Changelog and semantic versioning.

### [0.2.0] - 2026-11-23

- Added: `fide build` end-to-end command (validate -> codegen -> syntax pre-flight -> AST write-back); `--check` verifies determinism and syntax, exits 70 without writing on failure.
- Added: recursive `Semantics(identifier:)` location with actionable diagnostics for missing/duplicate/invalid source.
- Added: strict round-trip flat delta YAML plus `withOverride`, `clearNode`, and `FideProject.writeDelta` for the write-back loop.
- Added: protocol-driven token-ref and block-registration validation with actionable Chinese diagnostics.
- Added: four-breakpoint codegen, official emitters, VM Bridge selection/hot reload, and desktop VM toolbar controls.
- Added: desktop five-panel shell on real data; editable properties, conflict arbitration, save/reload, breakpoint switching, validation status, project path input, canvas/outline drag with intent write-back, and clearly labelled source-preview canvas.
- Added: macOS release script (`scripts/release_macos.sh`) producing ZIP + DMG; release/acceptance docs and write-back tests.
- Added: IDE workspace (project file tree, text tabs, output/problems panels), save/undo/redo loop, keyboard shortcuts, and cross-platform CI artifact entries.
- Changed: starter_app consumes the generated file directly, so runtime and generated output cannot drift.
- Tests: `dart test packages/ide_core` 50 cases, `flutter test packages/ide_app/test` 10 cases. `dart analyze` was clean at the time; that no longer holds — see 15.3 for the 23 diagnostics now present.

### [0.1.0] - 2026-11-18

- Added: Dart pub workspace skeleton (`ide_core` / `material_sdk` / `ide_app` / `cli`).
- Added: 47 design tokens, four breakpoints, seven block property types and `spec.yaml` parsing.
- Added: five-rule validator, base + delta composition, `fide validate` / `fide blocks`, and exit-code contract.

---

## 17. Roadmap

| Item | Target version | Status |
|---|---|---|
| `ast_writer` recursive visitor and syntax check | 0.2.0 | Done |
| codegen: leaf → container → breakpoint → delta | 0.3.0 | Done |
| `vm_bridge` selection and runtime values | 0.4.0 | Done |
| Conflict and sync panels on real data | 0.5.0 | Done |
| Desktop GUI packaging and manual interaction pass | 0.6.0 | Done: `scripts/release_macos.sh` + `docs/acceptance.md`; macOS release build and packaging verified |
| Benchmarks and full golden-test coverage | 0.6.0 | Planned |

All non-commitments, adjusted as needed.

---

## 18. Contributing

- Environment: Flutter 3.32+ / Dart 3.14+; `dart pub get` is all you need.
- Branches: `main` stays buildable; work happens on `feat/` or `fix/`.
- Commit messages: `<type>(<scope>): <subject>`, scope from (`core` / `sdk` / `app` / `cli` / `design`).
- Contributors sign the DCO (Developer Certificate of Origin) with `git commit -s`.
- Full process in [CONTRIBUTING.md](CONTRIBUTING.md).

---

## 19. Copyright and License

Copyright © 2026 ntars and contributors. Licensed under Apache-2.0 / MIT.

Licensed by directory, using only Apache License 2.0 and MIT. Full text in [LICENSE](LICENSE) (Apache-2.0) and [LICENSE-MIT](LICENSE-MIT) (MIT); routing in [LICENSING.md](LICENSING.md).

| Path | License |
|---|---|
| `packages/ide_core/` `material_sdk/` `cli/` `design/` `blocks/` | Apache-2.0 |
| `packages/ide_app/` `templates/` `docs/` `.github/` | MIT |

**Why Apache-2.0 for the core**: it adds an explicit patent grant (section 3) and NOTICE retention (section 4d) over MIT. Block authors care most about patent risk, and this removes it.

**Generated-code exemption**: all code generated with Flutter-IDE belongs to the user and is not restricted by this project's licence.

**Trademark**: "Fide" and its marks belong to ntars; the code licence grants no trademark rights. See [TRADEMARK.md](TRADEMARK.md).

**No copyleft components** (GPL / LGPL / AGPL / MPL): permissive licences cannot absorb copyleft. See [NOTICE](NOTICE).

---

## 20. NOTICE and Open-Source Compliance

Third-party summary:

| Component | Purpose | License |
|---|---|---|
| `package:analyzer` | AST parsing and range write-back | BSD-3-Clause |
| Flutter SDK / Dart SDK | UI and runtime | BSD-3-Clause |
| Remaining dev dependencies | Tests and lint | See each `pubspec.yaml` |

Full inventory and the generated-code exemption are in [NOTICE](NOTICE).

---

## Related Files

- Architecture and module boundaries: [`docs/architecture.md`](./docs/architecture.md)
- Intent schema (the contract between editor and model): [`docs/intent-schema.md`](./docs/intent-schema.md)
- Block protocol (range write-back mechanism): [`docs/block-protocol.md`](./docs/block-protocol.md)
- Acceptance checklist: [`docs/acceptance.md`](./docs/acceptance.md)
- Baseline snapshot: [`docs/baseline.md`](./docs/baseline.md)
- Release process: [`docs/release.md`](./docs/release.md)
- Contributing: [`CONTRIBUTING.md`](./CONTRIBUTING.md) · [`docs/contributing.md`](./docs/contributing.md)
- Security policy: [`SECURITY.md`](./SECURITY.md)
- Trademark rules: [`TRADEMARK.md`](./TRADEMARK.md)
- Licence layering and routing: [`LICENSING.md`](./LICENSING.md) · Third-party components: [`NOTICE`](./NOTICE)
- Chinese version: [`README.md`](./README.md)
