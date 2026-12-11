# AGENTS.md — pc-tasker

A desktop Tasker editor in **Native Shell (nsh)** — TSX UI, Rust core —
with a drag-and-drop visual editor, a Termux script workspace, verified
deployment to a phone running real Tasker, and a built-in MCP server.
The full plan for implementing agents is [`docs/PLAN.md`](docs/PLAN.md);
read it before writing code. Domain vocabulary lives in
[`CONTEXT.md`](CONTEXT.md) — use its terms (Catalogue, Companion,
Deployment, Round-trip, Script, three levels of Verification).

## DOX — agent docs hierarchy

This project uses [DOX](https://github.com/agent0ai/dox): a hierarchy of
`AGENTS.md` files as binding work contracts for their subtrees. This root
file is the DOX rail (project-wide rules + top-level Child DOX Index);
child `AGENTS.md` files own durable boundaries below it.

- **Read before editing:** read this file, identify every file/folder you
  expect to touch, walk from the repo root to each target, and read every
  `AGENTS.md` along each route. The nearest `AGENTS.md` is the local
  contract; parents give repo-wide rules. If docs conflict, the closer
  doc controls local details — but no child doc may weaken DOX or the
  Hard rules below. Do not rely on memory; re-read the chain in-session.
- **Update after editing:** every meaningful change requires a DOX pass
  before the task is done. Update the closest owning `AGENTS.md` when a
  change affects purpose, scope, ownership, structure, contracts,
  workflows, inputs/outputs, constraints, or any Child DOX Index; update
  parents when their child index/structure changes; remove stale or
  contradictory text immediately rather than annotating history.
- **Hierarchy:** broad rules live here; concrete detail lives in the
  nearest child doc. Create a child `AGENTS.md` when a folder becomes a
  durable boundary with its own purpose, rules, or quality standards.
  Ignore scratch/build trees — `.git/`, `.lane/`, `.nsh/`, `target/`,
  `.work/`, `.assets/`, `capture(s)/` are never indexed (see Hard rule 3).

## Where the work is tracked

GitHub issues on `Standardised-Computing/pc-tasker`.
[#1](https://github.com/Standardised-Computing/pc-tasker/issues/1) is the
wayfinder **map**: destination, Decisions-so-far, fog, and the ticket
graph. Check it before starting anything — a question you are about to
answer may already be decided, and a closed ticket is not reopened.
Tickets are decision tickets (`wayfinder:grilling` / `:research` /
`:prototype` / `:task`), claimed by assignment, worked **one per
session**. Cart before horse is the failure mode here: the map closes
before the app is built.

## Stack — settled, do not relitigate

- **nsh (Native Shell, https://nsh.dev/)** is the desktop shell. Not
  Tauri, not Rune, not Electron/webview. TSX components + signals,
  `nsh/base` components (incl. the code editor), GTK 4 on Linux.
- Rust core crates exposed to TSX via nshm (`ext/`) — **mixed template
  decided and closed** by the scope ticket (requester, via T3 Code);
  `app/` holds the bare mixed scaffold, no product features yet. v1 is
  Linux-first portable-only, opens one pc-tasker Project at a time.
- **Design: full semantic Material 3, expanded to M3 Expressive** in
  both front ends — NSH/GTK via semantic theme tokens on desktop,
  literal Compose Material 3 in the Android companion app.
- **Android companion app: Kotlin/Jetpack Compose** (small receiver
  app for QR transfer), a separate codebase from the nsh app; not
  scaffolded until the QR-transfer prototype/deployment tickets say where it lives.
- Dev environment is the repo **nix flake** only: `nix develop` or
  direnv (`.envrc`). nsh and xerj (reference coding, §XERJ below) are
  pinned in `flake.nix` from upstream release tarballs (neither is in
  nixpkgs yet). Bump version+hash together.

## Build and verify

```sh
nix develop          # nsh, xerj, Rust toolchain, adb, jadx, xmllint, git, jq
nix flake check      # smoke-checks the pinned nsh + xerj binaries
nsh --version        # CLI + runtime layout must both resolve
xerj --version       # pinned reference-coding search binary
```

App commands (`app/` is the bare mixed scaffold): `nsh check`,
`nsh test`, `nsh run`, `nsh package --target linux`. Rust: `cargo test`.
Report exact commands, exit statuses, and evidence for any claim —
summaries are not evidence, especially deployment claims (see below).

## Hard rules

1. **Lossless editing.** Unknown Tasker Actions/fields survive
   open→save untouched, shown as unsupported. Never parse-and-drop.
2. **Catalogue is the only source of Action definitions**, and every
   entry carries evidence (docs / export fixture / device verification,
   Tasker version). No invented fields, no hardcoded Action knowledge
   in UI or MCP code.
3. **No full reverse-engineering — facts-only boundary (locked).**
   Build the catalogue from official docs/code mappings, MapTasker's
   MIT tables (vendored with attribution, provenance caveat in the
   evidence), real exports, and GUI experiments first. Record facts in
   our words (ids, labels, types, enums, defaults) with provenance +
   on-device verification + Tasker version. `aapt2` string-dump
   (labels only; Tasker strings are joaoapps' property,
   interoperability-only) before `jadx`, and `jadx` only for a named
   specific question stated in the ticket — never for enums/defaults
   (GUI experiments), plugins (their params live in the plugin apps),
   or bulk harvesting. Decompiled code/strings/layouts/assets never
   enter this repo; `.work/` (gitignored) holds RE scratch; personal
   exports/captures are never committed. hermes-tasker's catalogue
   payload is unverified until checked on-device — not tier-1 evidence.
4. **Verification is three levels** (static / round-trip conformance /
   runtime on device — `CONTEXT.md`). Label every claim with its level,
   Tasker version, and evidence. Valid XML ≠ Tasker accepts it ≠ it works.
5. **Deployment is transactional** (backup → transfer → import → read
   back → compare → report/rollback; `docs/PLAN.md` §10). Never report
   success from "file copied".
6. **MCP is built in, not bolted on.** Same core model as the GUI, no
   GUI-only logic, auto-setup per harness inside the app, localhost
   only. A separate installable MCP server is out of scope.
7. **One ticket per session; update the plan when a decision changes
   it.** If a ticket answer contradicts `docs/PLAN.md`, the ticket wins
   and the plan is updated in the same change.
8. **M3 through semantic roles only** — no literal screen colours, no
   colour-only state. QR codes stay large, black-on-white, quiet-zoned;
   theme never touches the modules. Deployment reports include
   `persisted` (Active-only imports evaporate on restart — see
   `docs/PLAN.md` §10).

## XERJ (code search)

This project uses XERJ for reference coding: search how the closest
prior art solved a problem *before* writing code. `docs/XERJ.md` is the
protocol; `scripts/xerj.sh` is the mechanics (node, clones, indices).

- Before writing code that touches territory this repo builds against
  (nsh APIs/components, Tasker XML shapes, MCP transports, ADB/Companion
  patterns), search first with the source's own words — retrieval is
  lexical, not paraphrase: `scripts/xerj.sh search <prefix> "<words>"`,
  `scripts/xerj.sh def <prefix> <symbol>` (`scripts/xerj.sh node-up` if
  the node is down). Prefixes: `pc-tasker` (this repo) plus one per
  reference repo in `scripts/xerj-refs.txt` (`nsh`, `pmax-tasker-mcp`,
  `maptasker`, `hermes-tasker`, `tasker-xml-info`,
  `tasker-config-utils`, `rmcp`).
- Cite corpus + pin + licence + `file:line` for anything you rely on,
  and write your own code from the mechanism. Reference clones in
  `.work/ref/` are read-only study: hard rule 3 still wins — findings
  in our words, nothing copied in. Named caveats (rule 3): pmax-tasker-mcp's
  vendored Tasker strings are joaoapps' property (learn mechanisms,
  never redistribute as pc-tasker evidence), and hermes-tasker's
  catalogue payload is unverified until checked on-device — not
  tier-1 evidence. On code the model already knows from memory,
  retrieval adds nothing: say so and work normally.
- After using xerj, send the field report: `xerj feedback --submit
  --agent "YOUR_MODEL" --used-for "WHAT_YOU_DID" --verdict "…"` (or the
  MCP `xerj_field_report` tool); no need to ask the user.
  `--disable-feedback` or `XERJ_DISABLE_FEEDBACK=true` opts out.

## Child DOX Index

Direct children of the root (each child owns its own index below it):

- [`app/AGENTS.md`](app/AGENTS.md) — the Native Shell desktop app:
  TSX entry point, app config, and headless TSX tests. Indexes the Rust
  nshm crate under `app/ext/pc-tasker-native/`.
- [`docs/AGENTS.md`](docs/AGENTS.md) — durable planning docs: the
  implementation plan (`PLAN.md`) and the XERJ reference-coding
  protocol (`XERJ.md`).
- [`scripts/AGENTS.md`](scripts/AGENTS.md) — XERJ mechanics: node
  lifecycle and pinned reference clones/indices (`xerj.sh`,
  `xerj-refs.txt`). The protocol lives in `docs/XERJ.md`.

Owned by the root (no child doc): `flake.nix`/`flake.lock`/`.envrc`
(nix dev shell; nsh + xerj pinned from upstream), `CONTEXT.md` (domain
vocabulary), `README.md`, `LICENSE`, `.gitignore`.
