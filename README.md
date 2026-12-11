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
and MCP prototypes, and the deployment/verification contract. The
implementation plan an agent follows after the map closes is
[`docs/PLAN.md`](docs/PLAN.md); the vocabulary is [`CONTEXT.md`](CONTEXT.md);
agent working rules are in [`AGENTS.md`](AGENTS.md).

No app code exists yet — by design. The flake, though, is real:

## Development

Everything runs in the nix flake (nsh is pinned from upstream releases,
since it is not yet in nixpkgs):

```sh
nix develop            # or: direnv allow   (.envrc uses the flake)
nsh --version          # pinned Native Shell CLI + Linux runtime
nix flake check        # smoke-checks the pinned nsh
adb devices            # phone/emulator, for transfer work
```

Inside the shell you also get the Rust toolchain (the Tasker core will
be Rust, exposed to TSX), `jadx` for the ticket-gated catalogue
questions, and `xmllint` for inspecting Tasker XML exports.

When the app template ticket closes, the app itself is scaffolded with
`nsh init` and run with `nsh run` — never with Tauri or Rune; this
project deliberately switched its native shell to NSH.

## The shape of the thing

- **Visual editor** — drag Actions from a catalogue-driven palette onto
  Tasks, reorder/nest by dragging, edit fields in typed forms.
- **Catalogue** — an evidence-tagged dataset of Tasker Actions, Events
  and States (docs + real exports + round-trip tests first; APK
  inspection only for specific factual gaps). Unknown Actions are
  preserved verbatim, never dropped.
- **Termux workspace** — `.sh`/`.py` scripts as project files, managed
  references from Actions, deployment to `~/.termux/tasker/`.
- **Verified deployment** — backup → transfer (ADB) → import into
  Tasker → read back → compare → report or roll back.
- **Built-in MCP** — the app detects installed harnesses (OpenCode,
  Claude Code, Codex, Pi, …), writes their MCP config for them, and
  serves the same project model over localhost. Nothing extra to install.

Domain words (Profile, Task, Catalogue, Companion, Deployment,
Round-trip, …) are defined once in [`CONTEXT.md`](CONTEXT.md) and used
everywhere else.
