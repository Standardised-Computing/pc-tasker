# AGENTS.md — scripts/

Parent contract: [`../AGENTS.md`](../AGENTS.md) (repo-wide rail; its Hard
rules, DOX rules, and §XERJ rule bind here). Read the chain root →
`scripts/` before editing. The search-before-coding protocol lives in
[`../docs/XERJ.md`](../docs/XERJ.md); this doc owns only the mechanics.

## Purpose

- XERJ mechanics for reference coding: finding the pinned `xerj`
  binary, the local node lifecycle, per-repo index prefixes, and the
  pinned shallow/sparse reference clones under `.work/ref/`
  (gitignored study trees — never source, never committed).

## Ownership

- Owns: `xerj.sh` (node/index/clone/search wrappers) and
  `xerj-refs.txt` (the machine-readable clone pin list: prefix, URL,
  branch, pin, sparse paths, licence, purpose).
- Does not own: the search protocol or its caveats (`docs/XERJ.md`,
  owned by `docs/`), the `xerj` version pin in the flake (repo root),
  or any state under `.work/` / the node data dir
  (`~/.local/share/pc-tasker/xerj-data`).

## Local Contracts

- One `--prefix` per repo, and no prefix may be a prefix of another
  (`pc-tasker` plus one per row of `xerj-refs.txt`).
- Reference clones are read-only study: findings in our words, nothing
  copied into this repo (root Hard rule 3 — facts-only, locked; see
  the pmax-tasker-mcp / hermes-tasker caveats in `docs/XERJ.md`).
- The node data dir stays outside every indexed tree; `node-up`
  refuses a data dir inside this repo. The embedder is lexical by
  decision, made before the first index — do not casually add
  `--embed-mode neural` (switching means a fresh data dir and a full
  re-index).
- Stop only the pid `node-up` recorded for this checkout, after
  checking its command line names our data dir — never `pkill xerj`.
- Autoindex exit discipline: `0` completed and `3`
  completed-with-junk are success; `4` needs a decision; a refused
  dataset is rebuilt under a new `--prefix` + `--state-dir`, never
  blind-retried or wildcard-deleted.
- Pins move by decision, in a diff: update the SHA in
  `xerj-refs.txt`, delete `.work/ref/<repo>`, re-run
  `refs-clone` + `refs-index`. Clones are never auto-pulled.

## Work Guidance

- Keep `xerj.sh` thin: lifecycle and wrappers only. When/why to
  search, what to cite, and the named caveats belong in
  `docs/XERJ.md` and root §XERJ — do not duplicate them here.
- Drive `xerj` with one `--url` spelling consistently (the script
  passes `127.0.0.1:9200` explicitly and self-heals the journal
  mismatch once with `--fresh`).

## Verification

- `bash -n scripts/xerj.sh` and `scripts/xerj.sh help` parse/smoke
  the mechanics; pin smoke (`xerj --version`) is covered by
  `nix flake check` at the repo root.
- A green run here proves the tooling only — retrieval claims still
  need cited `file:line` hits (root Hard rule 4).

## Child DOX Index

- (None — leaf doc; `xerj.sh` and `xerj-refs.txt` are owned directly
  above.)
