# pc-tasker — implementation plan for agents

> **Status: draft v0, written at wayfinder charting time.**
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
   experiments in Tasker itself. APK inspection (jadx, already in the
   dev shell) is a scoped tool for specific factual gaps — a parameter
   id, a default, an enum value — never the primary source, and never a
   source of code to copy. The exact boundary is a wayfinder ticket;
   until it closes, record facts with provenance and stop if unsure.

## 1. What this is / is not

**Is:** a desktop IDE for writing Tasker automations — a drag-and-drop
editor for Profiles/Tasks (Scenes per the scope ticket), a typed
Catalogue of real Tasker Actions/Events/States, a Termux Script
workspace, offline validation, round-trip checking against real Tasker,
transactional deployment to a phone over ADB, and a built-in MCP server
for coding harnesses.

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
  catalogue, validator, ADB, MCP) is exactly the "needs Rust" part, so
  the expected shape is the **mixed** template — but the template
  decision is wayfinder ticket-gated (TSX-only would force the core
  into JS; pure-Rust would change how the drag-drop UI is written).
  Do not scaffold `app/` until that ticket closes.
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
| Monaco Editor | `nsh/base` code editor (verify by prototype) |
| Separate `tasker-mcp` server | MCP inside the app (§11), same crates |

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
                                │  (nshm, if mixed template)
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

Proposed repo layout (locked by the template/scope ticket):

```
app/                      # nsh init output (template TBD by ticket)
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
    scenes/*.scn.xml        # only if the scope ticket includes Scenes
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

**How entries earn their fields, in order:**

1. Official Tasker documentation and developer code mappings
   (Action/Event/State codes and names).
2. Real exports: create the thing in Tasker on a phone, export, read
   the XML (`xmllint --format` is your friend). One fixture per
   confirmed shape.
3. Controlled experiments: round-trip (§7) each shape; record what
   Tasker keeps, drops, or normalises.
4. **Only now**, for a specific field still unknown (internal param id,
   hidden enum, default): inspect the APK with jadx, scoped to that
   question. Record the _fact_ and how it was verified; `.work/` stays
   gitignored; no decompiled code, strings, or layout ever enters this
   repo. If the RE-boundary ticket has closed, follow it exactly.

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

- Parse with `quick-xml` (Rust). Keep a lossless representation: typed
  nodes for catalogue-known shapes, raw preserved nodes for everything
  else, unknown attributes included.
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
   export into Tasker → export again → parse → diff against intent.
   Silently dropped/normalised fields are bugs here even if level 1
   passed. Keep before/after pairs in `fixtures/roundtrip/`.
3. **Runtime (needs the phone):** deploy (§10), run named test Tasks,
   capture results/errors/logs, assert expected variables/output.
   Test descriptions live in the Project's `tests/` so MCP and the GUI
   run the same tests.

Claim discipline: never write "verified" in a commit, UI string, or
reply without saying which level, on which Tasker version, against
which fixture/device. "Valid XML" alone proves almost nothing.

## 8. Visual editor (drag-and-drop)

Built with stock nsh TSX (`nsh`, `nsh/base`, `nsh/desktop`):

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
- **Script jump:** any Action referencing a Script has "Open Script"
  taking you to §9 with that file loaded. Renaming/moving a Script in
  the Project rewrites its references in the same operation.
- Undo/redo over model operations (the same operations MCP calls), so
  either front door can undo the other's change cleanly.

Feasibility risk to burn down first (prototype ticket): how natural
drag-and-drop with nesting feels in pure nsh TSX views, and whether a
canvas or a structured list with drag-reorder is the right v1 shape.
Prototype that before building the full editor on an assumption.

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
2. **ADB over Wi-Fi** — same flow, `adb connect` first.
3. **Companion HTTP** — the Companion Tasker project (§3) exposes
   safe, scoped endpoints; the PC reaches it via `adb forward`
   (USB-local, no LAN exposure by default).

**The flow is transactional:**

1. Snapshot/backup the phone's current Tasker config (and note Tasker's
   editor-vs-running config split: changes must be explicitly persisted
   or they evaporate — read back, always).
2. Validate the Project on the PC (level 1; level 2 if a device is in
   the loop).
3. Transfer XML + Scripts; import into Tasker; install/refresh the
   Companion if needed.
4. **Read the config back** through the Companion/ADB and compare
   against intent (ids, Actions, Script files + hashes).
5. Report per-item success/failure; on mismatch offer/perform rollback
   to the snapshot. UI and MCP both show this report; neither may show
   a bare green tick for "copied".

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
| 3 | nsh app shell: Project explorer, open/import/export real Tasker files, typed Task/Profile editors (list-based OK here) | A real exported Project from a phone opens, edits, saves, and re-imports into Tasker unchanged in meaning (level 2 spot-check) |
| 4 | Drag-and-drop Task editor (§8) on the shared model | Palette→canvas nesting/reorder works for If/loops; unknown Actions movable, preserved |
| 5 | Termux Script workspace (§9) + reference management | Create Script, reference it from a Task, rename Script → references follow; missing-Script validation fires |
| 6 | Deployment (§10): ADB + Companion, backup/read-back/rollback report | Deploy a fixture Project to a real phone; read-back diff empty; break one thing on purpose and watch rollback/report catch it |
| 7 | Built-in MCP (§11): auto-setup pane + tools over the same model | A fresh harness (pick one per OS in the ticket) drives list→edit→validate→export with the GUI closed-then-open showing the same state |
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

## 15. Open decisions (wayfinder tickets own these)

The map (issue #1) holds the live ticket list; in prose:

- v1 scope + nsh template (TSX / mixed / Rust) — gates all scaffolding.
- Prior-art survey (formats, licences, reuse vs learn) and the
  docs-vs-exports catalogue harvest — gates the RE boundary.
- NSH capability check (drag-drop gestures, code editor, subprocess
  `adb`, localhost server, file dialogs) — gates editor/MCP shapes.
- Real test-device setup (Tasker + Termux versions, sample exports).
- RE boundary, catalogue schema + evidence rules, Project format.
- Drag-drop editor prototype; Termux workspace prototype;
  one-click MCP setup prototype.
- Deployment/verification contract (what "verified" requires per level).

Until those close, this file is the best current plan — follow §0 and
§5–§7 strictly, and treat §3/§8/§11 layouts as proposals to confirm,
not foundations to pour concrete on.
