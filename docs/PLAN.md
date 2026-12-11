# pc-tasker — implementation plan for agents

> **Status: draft v1 — updated after the prior-art and catalogue-harvest
> research tickets closed, and after the requester's T3 Code answers
> (mixed TSX+Rust template; full semantic M3 expanded to M3 Expressive;
> Kotlin/Jetpack Compose companion app for QR transfer; emulator-first
> verification with the real phone joining later; Linux-first; full
> Scene editor in v1; facts-only RE boundary locked; NSH capability
> receipts landed; scope/template ticket closed — one pc-tasker Project
> at a time in v1, bare mixed scaffold in `app/`).**
> This plan is the hand-off document an implementing agent follows _after_
> the wayfinder map closes. The map (GitHub issue #1,
> https://github.com/Standardised-Computing/pc-tasker/issues/1) governs:
> if a closed ticket decision contradicts this file, the ticket wins and
> this file gets updated in the same change. Read `AGENTS.md`,
> `CONTEXT.md`, and the map before writing any code.

## 0. Non-negotiables

These come from the project owner and override any taste you have:

1. **Native Shell (nsh), not Tauri, not Rune, not a webview stack.**
   The desktop app is an [NSH](https://nsh.dev/) app: TSX UI on the
   native Rust engine (GTK 4 on Linux). Anywhere an older note says
   "Tauri", "Svelte", or "Monaco", read "nsh" below — §2 has the mapping.
2. **Drag-and-drop editing stays.** The visual editor is drag-and-drop
   first: drag Actions from a palette onto a Task, drag to reorder,
   nest control-flow Actions. Keyboard and form editing exist alongside
   it, never instead of it.
3. **MCP is built into the app.** No separate MCP server for the user to
   install, configure, or keep running. The app detects installed coding
   harnesses, writes the config each one needs, and serves MCP itself.
   A harness must be able to inspect/edit/validate/deploy through the
   same project model the GUI edits — one model, two front doors.
4. **Tasker on the phone is the execution engine.** We do not recreate
   Tasker, fake its runtime, or claim success without it. What the PC
   side may claim is: _generated correctly_ (levels 1–2) and _accepted
   and behaving on this phone_ (level 3). Say which level you mean.
5. **Lossless editing.** Opening and saving a Tasker project must never
   destroy anything we don't understand. Unknown Actions/fields are
   preserved verbatim and shown as unsupported. A test must prove this.
6. **Termux Scripts are first-class files**, not strings inside an
   Action. The editor manages them, Actions reference them, deployment
   transfers them, validation checks the references both ways.
7. **Deployment is verified or it did not happen.** Backup → transfer →
   import → read back → compare → report (or roll back). "File copied"
   is never reported as success.
8. **No full reverse-engineering of Tasker.** The Catalogue (§5) is built
   from official docs/code mappings, real exports, and controlled
   experiments in Tasker itself. Research has now quantified this:
   codes+names are officially solved, ~418 typed Actions seed from
   Map-Tasker's MIT table, and enums/defaults/version behaviour are
   closable only by GUI experiments (the only method that found the
   known default bugs). APK inspection (`aapt2` string-dump first,
   jadx second — both scoped, jadx already in the dev shell) is
   justified only for a specific arg-label ambiguity or new-code
   enumeration, never for enums/defaults/plugins/bulk harvesting, and
   never as a source of code to copy. The exact boundary text is the
   "reverse-engineering boundary" ticket; until it closes, record
   facts with provenance and stop if unsure.
9. **Design language is Material 3, expanded to M3 Expressive** — full
   semantic M3 (colour roles, type/shape scales, component states,
   light/dark, accessibility) on both surfaces: token-mapped onto
   NSH/GTK on the desktop, literal Compose Material 3 in the Android
   companion app. M3 Expressive moments are deliberate and few;
   routine editing surfaces stay calm, accessible, and dense where the
   work is dense. See §2.
10. **Phone transfer has a clear-QR path with an Android companion app.**
    The PC shows a large, theme-independent QR; the Kotlin/Compose
    companion app scans it and receives the project (§10). QR codes
    themselves are always black-on-white with a quiet zone — M3 styles
    the dialog around them, never the modules.

## 1. What this is / is not

**Is:** a desktop IDE for writing Tasker automations — a drag-and-drop
editor for Profiles, Tasks **and Scenes**, a typed
Catalogue of real Tasker Actions/Events/States, a Termux Script
workspace, offline validation, round-trip checking against real Tasker,
transactional deployment to a phone over ADB, and a built-in MCP server
for coding harnesses.

**v1 scope (settled via T3 Code grilling; scope/template ticket
closed):** Linux-first with portable NSH APIs (no direct GTK;
macOS/Windows packaging explicitly later, not v1); **full Scene editor
in v1** (full Profiles + Tasks + Scenes surfaces; Actions/Events/States
typed only with Catalogue evidence, Unknown/opaque-preserved otherwise;
plugin Actions as evidence-templates, Termux:Tasker included, opaque
passthrough otherwise); verification starts on an **emulator
provisioned in the flake**, with the real phone (available) joining
later as the authoritative device target; **one pc-tasker Project open
at a time** (opening another closes the current one; the Built-in MCP
and Deployment target that one Project) — multiple Projects, tabs or
windows explicitly later. Still open: scene element-type coverage
(Catalogue ticket).

**Is not:** a Tasker replacement, a phone-side runner, a cloud service,
an account/sync system, or a generic XML editor with a Tasker skin.
The old PC Tasker editors died because they rotted against Tasker's
format. Everything in §0 exists so this one doesn't: the Catalogue is
evidence-tagged data we maintain, round-trips are tested against real
Tasker, and unknowns survive.

## 2. Stack — Native Shell, concretely

Facts from https://nsh.dev/docs (checked at charting time; re-check
before building — nsh is young):

- One `nsh` executable creates, runs, type-checks, tests and packages
  apps: `nsh init`, `nsh run`, `nsh check`, `nsh test`, `nsh package`.
  No npm needed for a TSX app; `nsh` serves its own module and types.
- A TSX app is `App.tsx` + `nsh.json` + `tsconfig.json`. Components run
  once and read **signals**; only elements that read a changed signal
  update. Layout is flexbox; `class` takes Tailwind utilities,
  `style={{…}}` takes typed style objects.
- On Linux the backend is **GTK 4** (≥4.14) with system text input.
  `nsh/base` provides unstyled base components — navigation, dialogs,
  menus, tabs, selects, data tables, **a code editor**, rich text —
  which the app styles. There is no Monaco; the Script editor is built
  on `nsh/base`'s editor unless a prototype proves it inadequate.
- Rust where it is needed: a TSX app imports Rust through **nshm**
  crates in `ext/`; a whole app can also be Rust. Our core (XML,
  catalogue, validator, ADB, MCP) is exactly the "needs Rust" part.
  **Template decision: mixed** (TSX UI + Rust core via nshm), chosen
  by the requester via T3 Code and formally closed by the
  scope/template ticket (Scenes/platforms/one-vs-many Projects resolved
  in §1 above). `app/` holds the bare mixed scaffold
  (`nsh init --template mixed`, Rust crate `ext/pc-tasker-native/`),
  template output only — no product features until the remaining
  wayfinder tickets close.
- Packaging is `nsh package --target linux` (a directory + `.tar.gz`
  with a `.desktop` entry). macOS/Windows packaging needs those hosts;
  Linux-first is the plan, portability is kept by staying on stock
  nsh APIs and not touching GTK directly.
- The dev environment is the repo **nix flake** (`nix develop`, or
  direnv via `.envrc`). nsh is not in nixpkgs; `flake.nix` packages the
  pinned upstream Linux release (v0.9.0 at charting) with its runtime
  layout intact and autoPatchelf'd against nix GTK/WebKitGTK libs.
  The shell also provides the Rust toolchain, `adb`, `jadx`, `xmllint`.

Old-stack → new-stack mapping (for anyone bringing notes from the
Tauri-era draft of this plan):

| Tauri-era draft said | Do this instead |
| --- | --- |
| Tauri 2 shell | `nsh run` / `nsh package --target linux` |
| Svelte 5 frontend | TSX components + signals from `nsh` |
| Rust backend in `src-tauri` | Rust crates (§3), exposed via nshm `ext/` if mixed |
| Monaco Editor | `nsh/base` code editor (proven for shell/python — see receipts below) |
| Separate `tasker-mcp` server | MCP inside the app (§11), same crates |

### Design system: Material 3 + M3 Expressive, on two surfaces

- **Desktop (nsh/GTK 4):** M3 as a *semantic token system* mapped onto
  NSH. The M3 colour-role set (`primary`/`on-primary` (+ containers),
  `surface` and its container levels, `onSurfaceVariant`,
  `outlineVariant`, `error`/`errorContainer`…) becomes the app's theme
  tokens via `nsh.json` `"theme"` and typed styles — screens reference
  roles, never literal colours. Type scale and shape scale are tokens
  too. Light/dark follows the desktop. Components are `nsh/base` views
  styled to M3 purpose/state semantics (buttons by emphasis, fields
  with real error states, navigation rail↔bar by width, switches,
  chips for selection not actions…), while keeping GTK's native text
  input, focus and accessibility — NSH's platform views are a feature,
  not a gap to paper over.
- **M3 Expressive expansion:** a small number of deliberate expressive
  moments (emphasised primary actions, containment/motion that explains
  state or hierarchy). Routine, dense editing surfaces stay calm;
  expression never wins over hierarchy, contrast, target size, or
  non-colour state cues. Deliberate departures from M3 are written down
  with reasons (the M3 prototype ticket owns the list).
- **Android companion app:** literal `androidx.compose.material3` —
  this is the reference implementation the desktop tokens mirror.
- The exact token mapping and component coverage are proven by the
  "M3 Expressive theme in NSH" prototype ticket; until it closes,
  treat this section as the contract, not a finished token table.

### NSH capability receipts (research ticket #5, nsh 0.9.0, headless)

Proven with scratch apps in the flake (`nsh test` 9/9 in both a TSX-only
probe and a mixed probe with a Rust `ext/` crate; full table and
receipts on the ticket). The constraints an implementer must design
around — none are blockers:

- **Drag-and-drop is a custom gesture engine.** `PanResponder` +
  animated values reorder rows headlessly (`drag`/`dragAndHold`+`drop`
  assert mid-drag state), but there is no generic drag-source/
  drop-target API (only `DockArea` tabs, `Resizable`, OS file drop).
  Palette→canvas, insertion lines, hit-testing (cached `measure()`
  rects) and edge auto-scroll (`scrollTo`) are our code; nested-drop
  behaviour is unproven until the prototype asserts it. Ship keyboard
  move/duplicate equivalents alongside, and context menus exist
  (`Menu.popup`/`onContextMenu`).
- **Code editor works:** `nsh/base` `<Editor>` renders shell/Python
  with line numbers, find/replace (`search`, `ref.replaceAll`),
  `readOnly`, folding, diagnostics pass-through. The app supplies its
  own find-bar UI.
- **Subprocess & streaming:** TSX `process.run`/`spawn(lines)` works
  under exact-name execute grants (no shell, restricted child env,
  `cwd` must be inside an `fs.write` root, 32 children/VM). In Rust
  ext, `Callback` is `Rc`-backed and **not `Send`** — streaming
  callbacks and file-watch events use a channel fed by a blocking job,
  pumped on the engine thread inside an **async** module fn
  (`notify` crate proven end-to-end this way). Declaring capabilities
  denies `<Window>` unless `"windows": true`.
- **Localhost MCP server works in-process:** a Rust-thread
  `TcpListener` on `127.0.0.1:0` answered JSON-RPC while the UI stayed
  responsive. Full streamable HTTP (SSE/sessions) is our code on
  tokio/axum-in-a-thread; **stdio from the packaged binary is unproven**
  (stdout pollution, `--mcp` argv) and is a prototype-ticket item.
  Rust ext runs outside TSX capabilities — token/session auth is ours.
- **Dialogs & files:** TSX `Picker.pickFiles` returns bytes, not paths;
  there is no TSX folder-picker/save-dialog/watch API. Folder/save
  dialogs come from Rust ext (`pick_paths`, `pick_save_path` — proven
  callable; needs one real-GUI pass). TSX `fs/promises` is capped
  (read ≤64 MiB, write ≤8 MiB/call); Rust `std::fs` past that.
- **M3 tokens work; accent following doesn't (yet):** a full M3 role
  set mapped into NSH theme tokens switched exact hexes light↔dark
  headlessly, with M3 roles kept as their own tokens. Type/shape
  scales are manual token mappings. Light/dark follows the desktop
  (XDG portal); there is no Linux accent-colour API — dynamic colour
  would be custom portal/GTK → `setTheme`, an optional prototype gap.
- **QR:** no built-in component. Proven path: Rust `qrcode` crate →
  module matrix → TSX `<Canvas>` black-on-white, 4-module quiet zone,
  crisp at any size. Literal `#000/#fff` only.
- **Packaging caveat (important):** `nsh package --target linux` works
  and produces the documented shape, but a binary built **inside
  `nix develop` embeds nix-store RUNPATH** and will not run on stock
  Ubuntu. Release packaging happens outside nix (stock distro, old-
  enough glibc) — flake-built packages are for testing only. First
  package took ~8 min (release-runner link); budget CI accordingly.
- **Flake caveat:** nsh components (`tui`, `android`, `web`, `gpui`)
  install next to the CLI, which is a read-only nix-store path — so
  `--target tui` fails in this flake today. Headless `nsh test` is
  unaffected (note: default idiom is iOS; pass `platform:"linux"` for
  process/fs tests, and test-file `fetch` has no network stack — use a
  Rust loopback client). Fix when a prototype needs a component.
- **Android target is the wrong tool for the companion** (receipted:
  needs SDK/NDK, camera is photo-only, QR scanning needs ML Kit glue)
  — which validates the settled Kotlin/Compose companion decision.

## 3. Architecture

Two rules: (1) GUI, MCP and any CLI call the **same core crates** — no
business logic in the UI layer, no second project model for agents.
(2) The UI is a view over the core model; drag-and-drop and MCP tool
calls mutate the model through the same operations.

```
                ┌────────────────────────────────────────┐
                │  pc-tasker app (nsh, Linux desktop)    │
                │                                        │
                │   TSX UI (drag-drop editor,           │
                │   Script workspace, MCP settings)      │
                │        │              │                │
                │        └──────┬───────┘                │
                │     Built-in MCP server (§11)          │
                │     localhost, auto-configured         │
                └───────────────┬────────────────────────┘
                                │  (nshm, mixed template)
                ┌───────────────▼────────────────────────┐
                │  Rust core crates                      │
                │  pc-tasker-xml      lossless XML I/O   │
                │  pc-tasker-catalogue  Action/Event/    │
                │                       State catalogue  │
                │  pc-tasker-validator  levels 1–2       │
                │  pc-tasker-device     ADB + Companion  │
                │  pc-tasker-core       Project model,   │
                │                       operations, MCP  │
                │                       tool logic       │
                └───────┬───────────────────┬────────────┘
                        │                   │
                 pc-tasker Project     Android phone
                 folder on disk (§4)   Tasker + Termux
```

**Wiring lessons adopted from prior art** (survey ticket, closed):

- The proven shape is pmaxhogan/tasker-mcp's: core crates do all XML
  work; the phone-side Companion is a *generated*, dumb, authenticated
  file/import/run endpoint. Generate the Companion project from
  sources and unit-test that the committed XML is never stale.
- MCP transport: **stdio child-process first** (harness spawns us; zero
  port/token UX), with an in-process streamable-HTTP bridge mode
  (override80 pattern: loopback-only, timing-safe bearer, token-length
  floor, body cap) for always-on harnesses. Logs go to stderr —
  never stdout; a chatty stdio MCP corrupts JSON-RPC.
- The dead tools all died the same way: hardcoding one Tasker format
  generation. Every survivor vendors an updatable table, re-extracts
  regularly, or refuses to guess. Our Catalogue (§5) is the updatable
  table; keep it that way.

Repo layout (template locked by the scope ticket; component layout
still proposed pending the prototype tickets):

```
app/                      # bare mixed scaffold (nsh init --template mixed)
  App.tsx  nsh.json  tsconfig.json
  src/                    # TSX components: editor, palette, forms, scripts
  ext/pc-tasker-native/   # nshm crate exposing core to TSX (mixed only)
crates/                   # the Rust core crates above (no UI in here)
fixtures/
  tasker-exports/         # real, minimised, non-personal exports
  roundtrip/              # before/after pairs for conformance tests
  invalid/                # configs that must fail validation, and why
docs/                     # PLAN.md (this), architecture, catalogue guide
flake.nix  AGENTS.md  CONTEXT.md  README.md
```

## 4. The pc-tasker Project (on-disk format for user work)

A pc-tasker Project is a folder. Ship one-command creation from the UI
(and from MCP). Layout defaults (the project-format ticket may refine):

```
MyAutomation/
  tasker/
    project.prj.xml
    profiles/*.prf.xml
    tasks/*.tsk.xml
    scenes/*.scn.xml        # full Scene editor in v1 (settled)
  scripts/
    backup.sh  monitor.py   # Termux Scripts (§9)
  assets/
  tests/                    # declarative runtime-test descriptions (§7)
  manifest.yaml             # name, ids, Tasker version targeted, scripts
                            # with per-script interpreter/permissions/args
  README.md
```

Rules:

- `tasker/` files are **Tasker's own formats, byte-faithful** except for
  our edits. We never invent a parallel XML dialect. Import = read real
  exports (single Task/Profile/Project, or a full backup); export =
  write the same shapes back, ids preserved.
- Every reference must resolve or be reported: Profile→Task,
  Task→Action plugin, Action→Script path, manifest→files on disk.
- Keep a local revision history (git-friendly: plain files, no binary
  project blob). If we later add SQLite, it caches catalogue/history —
  it is never the only copy of the user's project.

## 5. Catalogue — the heart of the project

A versioned dataset describing every Tasker Action, Event and State we
claim to understand. Editor forms, the validator, MCP tool schemas and
the palette are all **generated from it**; nothing hardcodes fields.

Each entry records, at minimum:

```yaml
id: <tasker numeric/typed id>
kind: action | event | state
name: Run Shell
category: Code
parameters:
  - id: <param id>
    type: string | integer | boolean | enum | variable | task-ref | …
    required: true | false
    enum: [...]            # when enumerated
    default: …             # only when verified, else null
plugin: null | <plugin id that must be installed>
versions: { min: …, max: null, verified: [<tasker versions tested>] }
evidence:
  docs: <url or "Tasker code mappings"> | null
  fixture: <path under fixtures/tasker-exports/> | null
  device_verified: true | false
  notes: <what we tested, in our own words>
```

(Illustrative shape only — the catalogue-format ticket locks the real
schema. No entry ships with invented values.)

**How entries earn their fields, in order** (coverage now measured by
the catalogue-harvest research ticket — codes+names solved officially;
Events/States have *zero* public typed specs; defaults are the killer
gap, found only by GUI experiments):

1. Official Tasker documentation and developer code mappings
   (Action/Event/State codes and names; prose parameter semantics).
2. Map-Tasker's vendored tables (MIT, with attribution): 418 Actions
   with arg id/name/type/mandatory, plus its overlay for Events,
   States, plugins and Scene elements. Seed data, not gospel — its
   provenance is asserted by its header, so entries still carry the
   evidence fields below and get device-verified over time.
3. Real exports: create the thing in Tasker on a phone, export, read
   the XML (`xmllint --format` is your friend). One fixture per
   confirmed shape. Exports give `argN` positions and real values but
   no labels — pair them with (1)/(2) or a GUI experiment.
4. Controlled experiments: round-trip (§7) each shape; record what
   Tasker keeps, drops, or normalises — including **editor defaults
   separately from spec defaults** (conformance found e.g. Perform
   Task priority defaulting to `%priority`, not `0`). Rule borrowed
   verbatim from prior art: *never hand-author an action's argument
   layout* — build it in the GUI, export, copy.
5. **Only now**, for a specific field still unknown (an argN→label
   ambiguity, new beta codes when official mappings lag): `aapt2`
   string-dump first (labels only — it cannot yield ids/types/enums/
   defaults; Tasker strings remain joaoapps' property, reproduced
   only to describe the action set for interoperability), jadx second,
   scoped to that question. Record the _fact_ and how it was verified;
   `.work/` stays gitignored; no decompiled code, strings, or layout
   ever enters this repo. Follow the RE-boundary ticket exactly.

Two further rules from prior art:

- **Plugins are evidence-templates, never synthesised** (hermes-tasker
  pattern): clone an exact exported Bundle, allowlist specific mutable
  keys, record `plugintypeid`. Plugin parameters belong to the plugin
  app's own edit activity, not to Tasker or to us.
- hermes-tasker's catalogue payloads (via Tasker 6.8 AI Helper system
  instructions, as claimed there) are a *lead*: verify provenance and
  contents on a real device before using them as evidence tier 1.

Prior art to study first (licence-check before copying anything —
studying architecture and formats is the point; check each licence in
the research ticket): **Map-Tasker** (browser editor over real XML),
**tasker-mcp** (companion phone project, snapshot/read-back, catalogue
extraction), **hermes-tasker** (typed generation + action catalogues),
**tasker_config_utils**, and the **Tasker XML Info** documentation.

**Unknowns are data too.** An Action with no catalogue entry renders as
an opaque, preserved card you can move but not field-edit. The
catalogue grows by evidence, never by guessing a field to make a form
prettier.

## 6. XML engine rules

- Parse in Rust into a **raw-spelling DOM** (prior art proves the bar:
  `serialize(parse(s)) === s`, byte-for-byte, preserving attribute
  order/quoting, entity spellings, BOM and CRLF; edits splice only the
  changed node). `quick-xml` may do the tokenising only if raw
  spellings survive; a re-indenting ElementTree-style round-trip
  (Map-Tasker's approach) is *not* good enough. Typed views for
  catalogue-known shapes sit over the raw tree; unknown nodes and
  attributes are preserved verbatim.
- Two documented format traps, handled from day one: `sr` indices
  sort lexicographically in the file (`act10` before `act2`) so
  logical order is the numeric suffix; and inputs may be single-line
  collapsed autobackups — never assume pretty-printed XML (the
  failure mode that killed tasker_config_utils).
- The verifier is two checks (Map-Tasker's `roundtrip.py` design):
  render→re-parse reaches a fixed point, and untouched objects are
  byte-identical after a save.
- Serialise back to Tasker's shapes: `.tsk.xml`, `.prf.xml`,
  `.prj.xml`, `.scn.xml`, full backups. Preserve ids Tasker assigned.
- Non-negotiable test: **open → save with no edits → byte-compare
  (modulo documented, Tasker-normalised differences)** on every fixture
  in `fixtures/tasker-exports/`. Any loss fails the build.
- Variable references (`%NAME`, arrays, scopes) are parsed and checked,
  not treated as opaque strings, wherever the catalogue says a field is
  a variable/expression.

## 7. Verification — three levels, always labelled

1. **Static (offline, CI):** XML well-formedness, catalogue conformance
   (types, required fields, enums), duplicate/missing ids, dangling
   Profile→Task and Action→Script references, manifest consistency.
   Runs on every change; `fixtures/invalid/` must all fail for the
   stated reason.
2. **Conformance (needs a phone/emulator with Tasker):** import our
   export into Tasker → export again → parse → diff against intent,
   including GUI-agreement checks (create in the GUI ↔ build in the
   model, both directions). Silently dropped/normalised fields are
   bugs here even if level 1 passed — prior art's conformance suite
   caught real default-value bugs (`%priority`, `bosta`, Show Scene
   checkboxes) that no static check can see. Keep before/after pairs
   in `fixtures/roundtrip/`. Verification **starts on an emulator**
   provisioned in the flake (test-setup ticket); the **real phone**
   (confirmed available) joins later and is authoritative for
   device-verified claims. Label every result with its target.
3. **Runtime (needs the phone):** deploy (§10), run named test Tasks,
   capture results/errors/logs, assert expected variables/output.
   Test descriptions live in the Project's `tests/` so MCP and the GUI
   run the same tests.

Claim discipline: never write "verified" in a commit, UI string, or
reply without saying which level, on which Tasker version, against
which fixture/device. "Valid XML" alone proves almost nothing.

## 8. Visual editor (drag-and-drop)

Built with stock nsh TSX (`nsh`, `nsh/base`, `nsh/desktop`), styled
through the §2 Material 3 token system (semantic roles only — primary
actions distinguishable from secondary/destructive, real focus/hover/
pressed/disabled/error states, AA contrast with non-colour cues;
M3 Expressive restraint: calm surfaces, expressive only where it
aids hierarchy):

- **Project explorer:** Projects → Profiles → Tasks → Scripts, with
  reference status (missing Task, missing Script, unknown Action).
- **Task editor:** an Action palette (searchable, grouped by catalogue
  category, plugin Actions marked with their dependency) and a **canvas
  / list you drag Actions onto and within**. Reorder by drag; nest
  If/Else/loop bodies by dropping inside them; duplicate/cut/paste
  Actions; every target shows a clear drop affordance.
- **Typed property forms** generated from the Catalogue: enums are
  pickers, booleans are switches, Task references are pickers, variable
  fields get syntax help. Fields the catalogue doesn't know are shown
  read-only from the preserved node — never hidden, never dropped.
- **Profile editor:** Event/State pickers from the catalogue, Conditions,
  and the Task it runs.
- **Scene editor (full, in v1):** element palette → drag onto the scene
  canvas, move/resize, property forms generated from the catalogue's
  scene-element types (MapTasker's overlay lists them), variable and
  Task bindings for taps/swipes. Unknown elements are preserved opaque
  cards, movable but not field-editable. Same custom gesture engine as
  the task editor, different surface — the drag-drop prototype spikes
  both.
- **Script jump:** any Action referencing a Script has "Open Script"
  taking you to §9 with that file loaded. Renaming/moving a Script in
  the Project rewrites its references in the same operation.
- Undo/redo over model operations (the same operations MCP calls), so
  either front door can undo the other's change cleanly.

Feasibility risk to burn down first (prototype ticket): the primitive
works (research ticket #5: `PanResponder` reorder proven headless) but
there is no generic drop-target API in nsh — palette→canvas,
insertion lines, nested hit-testing and edge auto-scroll are a custom
gesture engine we build and test (`dragAndHold` headless tests for
mid-drag states). The prototype must assert nested drops and judge,
with a human driving, canvas vs structured-list-with-drag-reorder as
the v1 shape. Do not build the full editor on an assumption.

## 9. Termux Script workspace

- Scripts are plain files in `scripts/` (`.sh`, `.py`, …) edited in the
  `nsh/base` code editor with syntax modes, and linted where a linter
  is available in the dev shell. Per-Script metadata lives in
  `manifest.yaml`: interpreter/command, default args, environment,
  executable bit intent.
- **References are managed:** inserting a Termux:Tasker / Run Shell
  Action can point at a Project Script (path rewritten for the phone's
  `~/.termux/tasker/` layout on deploy); validation reports Actions
  whose Script is missing from the Project _and_ Scripts the phone
  doesn't have yet.
- **Environment honesty:** Termux:Tasker runs scripts in a restricted
  environment (battery-optimisation exemption, `TERMUX_TASKER` plugin
  permissions, background-run limits). The UI surfaces the phone's
  Termux setup status via the Companion (§10) instead of letting users
  discover failures at runtime.
- Scripts transfer with Deployment (§10) and are read back the same
  way; a Script that didn't land is a failed deployment.

## 10. Phone transfer & Deployment

Order of transports (first reliable one wins):

1. **ADB over USB** — development default. `adb` from the dev shell /
   app's bundled calls; device discovery lists serials, never guesses
   when several are attached.
2. **QR-paired ADB over Wi-Fi** — no app needed: the PC renders a
   clear QR (`WIFI:T:ADB;S:<instance>;P:<password>;;`), the user scans
   it with stock Android Settings (Wireless debugging → Pair with QR
   code), and the Rust core discovers/pairs/connects via
   `_adb-tls-pairing._tcp` / `adb mdns services` (AOSP ADB Wi-Fi 2.0
   pattern). This QR and the companion-app QR below are distinct
   flows with distinct UI copy — never confuse them.
3. **Companion HTTP** — the Companion Tasker project (§3) exposes
   safe, scoped endpoints; the PC reaches it via `adb forward`
   (USB-local, no LAN exposure by default). Prior-art hardening,
   adopted: the Companion is **generated from sources** with a
   stale-XML test; auth is dispatcher-enforced loopback + a 64-hex
   bearer token from a token file, because Tasker's HTTP server binds
   all interfaces with no bind setting. Never default-bind a LAN IP.
4. **QR + Android companion app** — no cable, no ADB authorisation
   dance: PC shows a per-session pairing QR, the Kotlin/Compose
   companion app scans it, downloads the project from the PC's
   short-lived transfer server, verifies it, and hands it to Tasker.
   Detailed below.

**The flow is transactional:**

1. Snapshot the phone's current Tasker config before any mutation
   (keep the newest ~20; warn that snapshots contain secrets).
2. **Persist awareness, always:** Tasker holds an Active (running)
   config and a Passive (editor) config. Imports change only Active,
   are **lost on restart**, and a stale open editor overwrites them on
   save — confirmed independently by three prior-art projects. So:
   validate on the PC (level 1; level 2 if a device is in the loop),
   transfer XML + Scripts, import, then **persist explicitly**
   (editor save via ADB/uiautomator ~25 s on an unlocked screen, with
   clear manual fallback instructions). Every result reports
   `persisted: true/false` — never imply persistence you didn't do.
3. Install/refresh the generated Companion if needed (its version and
   token are part of the report).
4. **Read the config back** through the Companion/ADB and compare
   against intent (ids, Actions, Script files + hashes), keeping
   “could not ask the device” (unknown) strictly distinct from
   “asked, and it isn't there” (absent).
5. Report per-item success/failure **and** persistence; on mismatch
   offer/perform rollback to the snapshot. UI and MCP both show this
   report; neither may show a bare green tick for "copied".

**QR transfer + Android companion app** (Kotlin/Jetpack Compose,
Material 3 — chosen over an NSH Android app; no prior art exists, so
the QR-transfer prototype ticket owns the details):

- _PC side:_ “Send to phone” opens an M3 dialog with one large,
  centred, high-error-correction QR — black-on-white with quiet zone
  regardless of theme/dark mode — encoding a per-session payload
  (PC address, session id, token, expiry). It lives only while the
  session is open, regenerates per session, and shows a short manual
  entry code as a camera fallback. If the companion app is missing,
  the same dialog offers its install path (decide: PC-hosted APK over
  LAN vs release URL).
- _Server side:_ short-lived, token-gated transfer server serving the
  project package (Tasker XML + Scripts + manifest) with hashes.
  The pairing QR is the bearer secret for that session — treat its
  lifetime and LAN exposure accordingly (deployment ticket locks the
  exact posture).
- _Phone side:_ the Compose app scans → connects → downloads →
  verifies manifest/hashes → shows a per-item M3 result → hands off
  to Tasker (import intent with human confirmation and/or staging
  where the Companion project picks files up — prototype decides).
  Receiving files is **not** Tasker accepting them: the persist +
  read-back steps above still run and are reported through the app.

Device prerequisites the app checks and explains (never silently
assumes): Tasker installed + version in catalogue range, Termux and the
Termux:Tasker plugin where Scripts are used, USB debugging / ADB
authorisation, Companion installed. A setup ticket (§15) provisions a
real test phone/emulator early — level 2/3 work is blocked without one.

## 11. Built-in MCP — integrated, self-setting-up

The point: a user opens pc-tasker, clicks **"Enable for my coding
harness"**, and their harness (OpenCode, Claude Code, Codex, Pi, …)
can immediately work on the open Project. No `npm`, no separate repo,
no hand-edited JSON.

- **In-app MCP settings pane:** detects known harnesses on this machine
  (config-file locations and formats are a research ticket — they
  differ per harness: OpenCode `opencode.json`, Claude Code
  `.mcp.json`, Codex `config.toml`, Pi settings, …), shows per-harness
  status (not found / found / configured / connected), and on the
  user's click writes exactly the entry that harness needs — showing
  the diff/content it will write before writing.
- **Server:** lives in the app process (Rust core serves it; the app
  must be running — say so in the UI, and offer a headless
  `--mcp` / serve mode from the same binary for harness-only use).
  Proven feasible in-process (loopback JSON-RPC answered while UI
  responsive — research ticket #5); the packaged-binary stdio mode
  (stdout must stay clean, `--mcp` argv handling) is a prototype item,
  as is full streamable-HTTP completeness.
  Transport: stdio for harnesses that spawn servers, and/or streamable
  HTTP on **127.0.0.1 only** with a per-install token file (mode 0600)
  for harnesses that connect. Never bind a LAN interface by default.
- **Tools = core operations, nothing GUI-only.** Initial set (locked
  by the MCP prototype ticket): inspect/list Project (Profiles, Tasks,
  Scripts, references), search the Catalogue, get a Task/Profile as
  structured data, create/update/reorder Actions, validate (level 1,
  and trigger 2–3 when a device is connected), import/export Tasker
  XML, run a Project test, and Deployment — with Deployment behind an
  explicit confirmable step, never a silent side effect of an edit.
  Two prior-art lessons are baked in: keep **raw-XML tools alongside
  structured ones** (`get_*_xml` / `import_xml` — unknowns stay raw,
  and agents must not be able to strip them), and run throwaway work
  through a scratch task (`run_actions`) instead of whole-config
  imports. Keep the `#mcp`-comment per-task tool convention from
  dceluis/tasker-mcp (JSON args in `%par1` + `MCP#parse_args`) as a
  compat surface. Safety model to adopt: write allowlists judged by
  the object's *current* project (scope can't be widened by moving
  things), config-import as a separately-gated capability, snapshot
  ids surfaced in every mutation result, `persisted` reported.
- **Transports:** stdio child-process is the primary, zero-config
  mode (harness spawns the app binary with `--mcp`; logs to stderr
  only). The always-on mode is the in-process streamable-HTTP bridge
  pattern: loopback-only, timing-safe bearer check with a
  token-length floor, request body cap — the token comes from the
  same per-install token file the settings pane manages.
- **Unknowns stay unknown through MCP too:** tools return preserved
  raw nodes for unsupported Actions; an agent editing a Task must not
  be able to accidentally strip them. Round-trip (§6) tests run through
  the same code paths.
- The GUI reflects MCP-driven changes live (same model, §3); MCP
  responses reflect GUI edits and the current validation state.

## 12. Fixtures & tests

- `fixtures/tasker-exports/` — minimal, hand-/device-made exports, one
  per catalogue shape claimed. Strip anything personal (SSID names,
  paths, credentials) before committing; when in doubt, synthesise a
  small example on a test device instead of committing a real one.
- `fixtures/roundtrip/` — intended config + Tasker's re-export, with a
  notes file on every normalisation Tasker performs.
- `fixtures/invalid/` — must-fail configs, each named for the rule it
  breaks.
- Rust unit/integration tests beside the crates (`cargo test` in the
  dev shell); TSX tests via `nsh test`; `nix flake check` currently
  smoke-checks the pinned nsh (§2) and grows checks as the app appears.
- Device tests (levels 2–3) are labelled with Tasker version + device
  in their output; they never run silently against the developer's
  everyday phone configuration without the §10 backup step.

## 13. Build order (phases)

Each phase ends with evidence, not vibes: the named test/check passes
and its output is reported. Do phases in order; a later phase never
fixes a hole in an earlier one by accident.

| # | Deliverable | Done when |
|---|---|---|
| 0 | Wayfinder map closed: scope, template, catalogue/RE boundary, format, MCP shape, deployment decided; drag-drop + MCP-setup prototypes run | Map issue has no open tickets toward the destination; prototype findings written into tickets |
| 1 | Rust core: lossless XML parse/serialise for `.tsk/.prf/.prj/.scn.xml`, Project model | Open→save-noop test passes on every fixture; unknown nodes survive |
| 2 | Catalogue v0 (common Actions/Events/States, evidence-tagged) + static validator (level 1) | `fixtures/invalid/` all fail correctly; catalogue entries cite docs/fixture/device evidence |
| 3 | nsh app shell in the mixed template: M3/M3-Expressive theme tokens (§2), Project explorer, open/import/export real Tasker files, typed Task/Profile editors and list-based Scene/element property editors (OK here) | A real exported Project opens, edits, saves, and re-imports into Tasker unchanged in meaning (level 2 spot-check); theme renders light+dark from semantic roles only |
| 4 | Drag-and-drop Task editor + Scene canvas (§8) on the shared model | Palette→canvas nesting/reorder works for If/loops; scene elements drag/move/resize on canvas; unknown Actions/elements movable, preserved |
| 5 | Termux Script workspace (§9) + reference management | Create Script, reference it from a Task, rename Script → references follow; missing-Script validation fires |
| 6 | Deployment (§10): ADB (USB + QR Wi-Fi pairing) + generated Companion, snapshot/persist/read-back/rollback report; QR transfer via the Kotlin Compose companion app | Deploy a fixture Project to a real phone by cable **and** by scanning the QR with the companion app; read-back diff empty, `persisted: true`; break one thing on purpose and watch rollback/report catch it |
| 7 | Built-in MCP (§11): auto-setup pane + stdio tools (primary) and streamable-HTTP bridge mode over the same model | A fresh harness (pick one per OS in the ticket) drives list→edit→validate→export with the GUI closed-then-open showing the same state |
| 8 | Runtime testing/debug (level 3): Project tests, run-on-phone, log/result capture in GUI + MCP | A Project test fails on the phone and both front doors show the same failure with the Tasker error text |

Packaging (`nsh package --target linux`), README screenshots, and a
cold-user setup walkthrough land with phase 3's shell and are polished
at phase 8 — earlier if a phase needs a packaged binary to test with.

## 14. Rules for the implementing agent

1. Start every session by reading the wayfinder map, `CONTEXT.md`, and
   the ticket you claimed. One ticket per session. If your ticket's
   answer invalidates part of this plan, update this plan in the same
   change and say so.
2. Work inside `nix develop` (direnv does it for you). App commands:
   `nsh check`, `nsh test`, `nsh run`; Rust: `cargo test`. Report the
   exact command and exit status for anything you claim passes.
3. Catalogue entries need evidence (§5). "I think Tasker does X" is a
   hypothesis to test on a phone, not an entry.
4. Never drop, normalise, or "tidy" unknown XML. If a round-trip test
   shows loss, fix the engine or record the exact Tasker behaviour —
   don't widen the tolerance silently.
5. Never report a Deployment/test as passed without read-back evidence
   (§7 claim discipline applies to your own summaries).
6. Keep prior-art licences clean: check before reusing code from
   Map-Tasker / tasker-mcp / hermes-tasker etc.; when in doubt,
   reimplement from the documented format. No decompiled Tasker code,
   strings, or assets in this repo, ever.
7. Prefer the smallest change that closes the ticket. No Tauri/Rune/
   webview remnants, no second MCP server, no cloud anything — if you
   think you need one, that's a new ticket, not a unilateral decision.
8. Design through semantic M3 roles (§2), never literal colours in
   screens; M3 Expressive stays deliberate and calm on editing
   surfaces. QR codes are always black-on-white, large, with quiet
   zone — theme never touches the modules.

## 15. Open decisions (wayfinder tickets own these)

The map (issue #1) holds the live ticket list; in prose:

- v1 scope/template — **closed**: mixed TSX+Rust template (bare
  scaffold in `app/`); Linux-first portable, macOS/Windows packaging
  later; full Profiles/Tasks/Scenes with evidence-typed
  Actions/Events/States (plugin evidence-templates incl. Termux:Tasker,
  opaque otherwise); **one pc-tasker Project open at a time**, multiple
  Projects/tabs/windows later.
- Prior-art survey and docs/exports harvest — **closed**; their wiring
  lessons are folded into §§3/5/6/10/11 above.
- NSH capability check (drag-drop gestures, code editor, subprocess
  `adb`, localhost server, file dialogs, theme tokens, QR rendering)
  — gates editor/MCP/design shapes.
- Real test-device setup (**emulator first**, provisioned in the flake;
  real phone joins later as authoritative target; versions + sample
  exports recorded).
- RE boundary text — **locked** (facts-only, aapt2-first; see §0/§5 and
  `AGENTS.md` rule 3). Catalogue schema + evidence rules (incl. scene
  element-type coverage) and Project format remain open.
- Drag-drop editor prototype; Termux workspace prototype;
  one-click MCP setup prototype.
- M3/M3-Expressive theme prototype (token mapping onto NSH).
- QR transfer + Kotlin companion app prototype.
- Deployment/verification contract (what "verified" requires per level,
  incl. the persist step and QR-session security posture).

Until those close, this file is the best current plan — follow §0 and
§5–§7 strictly, and treat §3/§8/§11 layouts as proposals to confirm,
not foundations to pour concrete on.
