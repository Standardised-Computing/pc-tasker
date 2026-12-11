# AGENTS.md — app/ext/pc-tasker-native/

Parent contracts: [`../../../AGENTS.md`](../../../AGENTS.md) →
[`../../AGENTS.md`](../../AGENTS.md). Read the chain root → `app/` →
this crate before editing.

## Purpose

- The app's Rust: an nshm crate (`#[native_module("pc-tasker-native")]`)
  whose exports `App.tsx` imports from `pc-tasker-native`.
- Currently template scaffold only: a `Badge` component, a `Format`
  module, and a `Counter` class in `src/lib.rs`. This is where the
  Tasker core (XML, catalogue, validator, device, MCP — `docs/PLAN.md`
  §3) will be exposed to TSX; no product APIs exist yet.

## Ownership

- Owns: `Cargo.toml`, `Cargo.lock`, `src/lib.rs` (and future Rust
  modules under `src/`).
- Does not own: TSX UI or app config (`app/`), the crate's generated
  TypeScript declarations (`.nsh/types/pc-tasker-native.d.ts`, written
  by `nsh` on first build), or build output (`target/`).

## Local Contracts

- Doc comments are API: the `///` docs on the module, components,
  classes, props, and functions become their TypeScript declarations.
  Write them as the TS-facing contract.
- Register every export in `native()` in `src/lib.rs`:
  `registry.register::<…>()` (components), `.module::<…>()`,
  `.class::<…>()`. Nothing is exported to TSX unless registered there.
- Sync by default: a non-`async` fn runs inside the TSX call and
  returns its value; an `async fn` returns a Promise as an NSH task;
  a module fn taking `cx: &mut ModuleCx` is ordered with the UI.
- Keep `nsh-core` / `nsh-base` versions pinned to the `nsh` release in
  the repo `flake.nix` (0.9.0 today); bump them together with the flake.
- Root Hard rules bind here with full force — above all lossless
  editing, Catalogue-as-only-source, and the facts-only
  reverse-engineering boundary (root rules 1–3). No invented Tasker
  fields and no hardcoded Action knowledge may enter this crate.

## Work Guidance

- Add a new crate only via `cargo new --lib ext/<name>` from `app/`
  plus `nsh add --path ext/<name>` (updates `nsh.json` dependencies).
- Rust edits rebuild and restart the app; TSX edits hot-update.

## Verification

- In the dev shell: `cargo test` in this crate directory, and
  `nsh test` from `app/` (headless; builds this crate with the app).
- A green check here is level-1 (static) verification only — claims
  about real Tasker behaviour need conformance/runtime evidence
  (root Hard rule 4).

## Child DOX Index

- (None — leaf doc; this crate's `src/` is owned directly above.)
