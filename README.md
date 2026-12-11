# pc-tasker

A desktop editor for [Tasker](https://tasker.joaoapps.com/) automations,
built in [Native Shell (nsh)](https://nsh.dev/) — the old PC Tasker editors
are abandoned, so this is the one that keeps up: it edits Tasker's real
formats, verifies its work against real Tasker, treats Termux scripts
as first-class files, schedules nothing on the phone until it can prove
Tasker accepted it, and ships a built-in MCP server so coding harnesses
can drive the same project model as the drag-and-drop GUI.

## Status

**Planning.** This repo was chartered with a wayfinder map
([issue #1](https://github.com/Standardised-Computing/pc-tasker/issues/1))
that decides scope, the nsh app shape, the Tasker catalogue strategy
(including how little reverse-engineering we actually need), the editor
and MCP prototypes, and the deployment/verification contract. Settled
already: mixed TSX+Rust nsh app, full semantic Material 3 expanded to
M3 Expressive design, a Kotlin/Compose companion app receiving projects
via a clear pairing QR, Linux-first portable packaging, a full Scene
editor in v1, and emulator-first verification (real phone joins later).
The prior-art wiring survey and the docs/exports
catalogue harvest have closed — their lessons are folded into the plan.
The implementation plan an agent follows after the map closes is
[`docs/PLAN.md`](docs/PLAN.md); the vocabulary is [`CONTEXT.md`](CONTEXT.md);
agent working rules are in [`AGENTS.md`](AGENTS.md).

No product code exists yet — by design; `app/` is only the bare mixed
nsh scaffold from the closed scope ticket. The flake, though, is real:

## Development

Everything runs in the nix flake (nsh is pinned from upstream releases,
since it is not yet in nixpkgs):

```sh
nix develop            # or: direnv allow   (.envrc uses the flake)
nsh --version          # pinned Native Shell CLI + Linux runtime
nix flake check        # smoke-checks the pinned nsh + xerj binaries
adb devices            # phone/emulator, for transfer work
```

Inside the shell you also get the Rust toolchain (the Tasker core will
be Rust, exposed to TSX), `jadx` for the ticket-gated catalogue
questions, and `xmllint` for inspecting Tasker XML exports.

Reference coding runs on a pinned [XERJ](https://xerj.org) too: this
repo and shallow clones of the closest prior art (nsh, tasker-mcp,
Map-Tasker, …) are indexed locally so agents search how they solved a
problem before writing code — protocol in
[`docs/XERJ.md`](docs/XERJ.md), mechanics in `scripts/xerj.sh`.

The app template ticket has closed: `app/` is the bare mixed scaffold
(`nsh init --template mixed`), run with `nsh run app` — never with
Tauri or Rune; this project deliberately switched its native shell to
NSH.

## The shape of the thing

- **Visual editor** — drag Actions from a catalogue-driven palette onto
  Tasks, reorder/nest by dragging, edit fields in typed forms.
- **Catalogue** — an evidence-tagged dataset of Tasker Actions, Events
  and States (docs + real exports + round-trip tests first; APK
  inspection only for specific factual gaps). Unknown Actions are
  preserved verbatim, never dropped.
- **Termux workspace** — `.sh`/`.py` scripts as project files, managed
  references from Actions, deployment to `~/.termux/tasker/`.
- **Verified deployment** — snapshot → transfer (ADB, QR-paired Wi-Fi,
  or the companion app) → import into Tasker → persist → read back →
  compare → report or roll back.
- **Clear QR phone transfer** — scan a large pairing QR with the
  Kotlin/Compose Material 3 companion app and the project lands on the
  phone — no cable, no ADB authorisation dance (ADB paths still work).
- **Material 3 / M3 Expressive design** — semantic M3 tokens and
  components on desktop (NSH/GTK) and in the companion app (Compose),
  light and dark.
- **Built-in MCP** — the app detects installed harnesses (OpenCode,
  Claude Code, Codex, Pi, …), writes their MCP config for them, and
  serves the same project model over localhost. Nothing extra to install.

Domain words (Profile, Task, Catalogue, Companion, Deployment,
Round-trip, …) are defined once in [`CONTEXT.md`](CONTEXT.md) and used
everywhere else.
