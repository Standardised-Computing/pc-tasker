# AGENTS.md — app/

Parent contract: [`../AGENTS.md`](../AGENTS.md) (repo-wide rail; its Hard
rules and DOX rules bind here). Read the chain root → `app/` before editing.

## Purpose

- The pc-tasker desktop app: a Native Shell (nsh) mixed-template app
  (TSX UI + Rust core via nshm).
- Currently the bare scaffold from `nsh init --template mixed` — the
  `Counter`/`Badge`/`Format` demo only, no product features yet. Product
  shape is governed by [`../docs/PLAN.md`](../docs/PLAN.md) after the
  wayfinder map (issue #1) closes; see root AGENTS.md.

## Ownership

- Owns: `App.tsx` (entry), `App.test.tsx`, `nsh.json`, `nsh.lock`,
  `tsconfig.json`, `README.md` (template readme), and future `src/`
  TSX modules as the app grows.
- Does not own: Rust crate internals (see Child DOX Index), the nix
  flake / dev shell (repo root), or planning docs (`docs/`).

## Local Contracts

- nsh only — never Tauri, Rune, or a webview stack (root Hard rules;
  `docs/PLAN.md` §0/§2). TSX components + signals; `nsh/base`
  components; GTK 4 on Linux via nsh, no direct GTK.
- Design: semantic Material 3 / M3 Expressive via theme tokens only —
  no literal screen colours, no colour-only state (root Hard rule 8).
- No hardcoded Action/Catalogue knowledge in the UI (root Hard rule 2);
  the UI renders the shared core model that the built-in MCP also uses.
- v1 opens one pc-tasker Project at a time; Linux-first portable-only.
- Generated state is not source: `.nsh/` (types, runner, output) and
  `target/` are gitignored build output — never edit or commit them.

## Work Guidance

- Run everything inside the repo nix dev shell (`nix develop` from the
  repo root, or direnv). `nsh` is pinned in `flake.nix`; bump its
  version and hash together.
- Search before writing nsh-API code (root §XERJ):
  `scripts/xerj.sh search nsh "<words>"` / `def nsh <Symbol>`, then
  cite corpus + pin + licence + `file:line` for anything relied on.
- Split the growing UI into modules under `src/` (`App.tsx` stays the
  entry); Rust exports are imported from `pc-tasker-native`.
- Edit the Rust side in the child crate (below), not from TSX workarounds;
  TSX edits hot-update, Rust edits rebuild and restart the app.

## Verification

- From this directory, in the dev shell: `nsh check` (type-check),
  `nsh test` (headless `App.test.tsx`), `nsh run` (this machine's backend).
- Package (Linux): `nsh package --target linux` — note the flake-built
  binary embeds nix-store RUNPATH; release packaging happens outside nix
  (see `docs/PLAN.md` §2).
- Report exact commands and exit statuses; a passing check here is
  level-1 (static) verification only (root Hard rule 4).

## Child DOX Index

- [`ext/pc-tasker-native/AGENTS.md`](ext/pc-tasker-native/AGENTS.md) —
  the Rust nshm crate exposing core types to TSX (`Badge`, `Format`,
  `Counter` scaffold today).
