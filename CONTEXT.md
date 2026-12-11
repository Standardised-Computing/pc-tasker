# CONTEXT.md — pc-tasker vocabulary

Use these words exactly. When a ticket or doc needs one of these concepts,
it uses this term, not a synonym. Sharpened during wayfinder planning; an
editing session that resolves a term updates this file inline.

## Tasker side (the phone runs real Tasker — that never changes)

- **Profile** — a Tasker unit: _when_ (an Event and/or State, plus Conditions)
  _then run a Task_. Exported as `.prf.xml`.
- **Task** — an ordered list of **Actions**, optionally with labels and
  control flow (If / Else / End If, loops, Goto). Exported as `.tsk.xml`.
- **Scene** — a Tasker screen/dialog built from elements and bound to
  variables. Exported as `.scn.xml`. v1 includes a **full Scene editor**
  (settled via T3 Code grilling); unknown elements stay opaque-preserved.
- **Project (Tasker Project)** — Tasker's own grouping of Profiles, Tasks,
  Scenes and variables on the phone. Exported as `.prj.xml`. Do not confuse
  with a **pc-tasker Project** (below).
- **Action** — one step inside a Task, identified by a numeric code plus
  typed fields (e.g. a "Run Shell" action's command, timeout, root flag).
  Some Actions are built in; some come from third-party **Plugins**.
- **Event** — a thing that happens once (Monitor on, HTTP Request received)
  and can start a Profile.
- **State** — a condition that is currently true (WiFi connected, battery
  level) and can gate a Profile.
- **Condition / Variable** — the guard on a Profile or Action, and the
  `%`-named values Tasks read and write (`%TIME`, `%PAR1`, local `%`/`%ERR`
  scopes, arrays with `()`/`(:)` indexing). Variable syntax is part of what
  the editor must validate, not just pass through.

## This app

- **pc-tasker Project** — a folder on the PC holding one user's automation
  work: exported Tasker XML (`tasker/`), Termux **Scripts** (`scripts/`),
  assets, a manifest and tests. It is our container format; Tasker's own
  formats stay exactly as Tasker exports them inside it. v1 opens **one
  pc-tasker Project at a time** (the Built-in MCP and Deployment target
  it); multiple Projects/tabs/windows are later.
- **Catalogue** — our versioned, evidence-tagged database of what Tasker
  Actions / Events / States exist and what fields each takes (types,
  required vs optional, enums, defaults, Tasker version range, plugin
  dependency, how we know). The editor, the validator and the MCP tools
  all read the Catalogue; none of them hardcode Action definitions.
- **Script** — a Termux-side source file in a pc-tasker Project (`*.sh`,
  `*.py`, …) that a Task invokes, normally through a Termux:Tasker action
  or a Run Shell action. Scripts are first-class project files with their
  own editor, lint, and on-phone existence checks — not text stuffed into
  an Action field.
- **Companion** — the small Tasker project we install _on the phone_ so the
  PC app can talk to Tasker over HTTP (safe settings, a local HTTP server,
  file access): the same idea as tasker-mcp's phone-side project. Ours is
  **generated from sources** (with a stale-XML test), never hand-built by
  the user. Not to be confused with the **Companion app**.
- **Companion app** — a small, separate Android app (Kotlin/Jetpack
  Compose, Material 3) whose job is receiving projects: the user scans a
  **Pairing QR** with it, it downloads the Project package from the PC,
  verifies it, and hands it to Tasker. It is a receiver, not an editor,
  and receiving files is not the same as Tasker accepting them.
- **Pairing QR** — the large, theme-independent QR the PC shows for a
  transfer session (companion-app pairing), distinct from the stock
  Android *wireless-debugging* QR used to pair ADB over Wi-Fi with no app
  at all. QR modules are always black-on-white with a quiet zone.
- **Transfer session** — the short-lived, token-gated window during which
  the PC's transfer server serves one Project package to the companion
  app. The Pairing QR is its bearer secret.
- **Persisted** — of an import/deployment: Tasker has saved it into _both_
  its Active (running) and Passive (editor) configurations. Imports alone
  change only Active and are lost on restart (and overwritten by a stale
  open editor), so every deployment reports `persisted` explicitly.
- **M3 / M3 Expressive theme** — the design system for both surfaces:
  full semantic Material 3 colour/type/shape/component tokens (mapped
  onto NSH theme tokens on desktop — M3 on desktop is semantics, not
  literal Compose components — and literal Compose Material 3 in the
  companion app), expanded with a few deliberate M3 Expressive moments.
  Screens use semantic roles (`surface`, `onSurface`, `primary`…),
  never literal colours.
- **Deployment** — transferring a pc-tasker Project to a phone _and proving
  Tasker accepted and persisted it_: backup → transfer → import → read
  back → compare → report or roll back. Copying a file is not a Deployment.
- **Round-trip** — import XML into real Tasker, export it again, and
  compare. What Tasker silently drops or normalises shows up here and
  nowhere else.
- **Unknown / unsupported** — an Action, field or XML fragment the editor
  does not have a typed form for. It is preserved verbatim and shown as
  unsupported; it is never discarded on load/save ("lossless editing").
- **Verification (three levels)** — (1) _static_: offline XML/catalogue
  validation on the PC; (2) _conformance_: round-trip against real Tasker;
  (3) _runtime_: run test Tasks on the phone and capture results/errors.
  "Valid XML" is only level 1. Every level-2/3 claim names its target:
  verification **starts on an emulator** provisioned in the flake; the
  real phone joins later and is authoritative for device-verified claims.

## Interfaces

- **Visual editor** — the drag-and-drop desktop UI in Native Shell: browse
  Profiles/Tasks, drag Actions onto a Task, reorder, edit fields in typed
  forms, jump to the Script a Task calls.
- **Built-in MCP** — the Model Context Protocol server that lives _inside_
  the pc-tasker app. The app detects the user's coding harnesses (OpenCode,
  Claude Code, Codex, Pi, …), writes the MCP config each one needs, and
  serves tools over localhost. There is no separate MCP server to install.
  GUI and MCP edit **one** shared project model — a change made either way
  is immediately visible the other way.
