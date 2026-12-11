# XERJ — reference coding for pc-tasker

> Set up 2026-12-11 on `lane-xerj`; folded into `main` via PR #16 the
> same day, reconciled with the locked facts-only RE boundary
> (AGENTS.md hard rule 3) and the closed scope ticket (mixed template,
> bare `app/` scaffold). XERJ is standing dev tooling under the
> wayfinder map — it supports research/prototype tickets and resolves
> none of them. XERJ is the local search engine our
> agents query *before* writing code: this repo and the open-source
> projects closest to what we are building are indexed on this machine,
> and an agent retrieves how they solved a problem instead of guessing
> or grepping whole trees. Upstream docs: <https://xerj.org/llms.txt>
> (that file outranks this one on any XERJ capability question;
> `xerj --help` outranks both).

Mechanics: [`scripts/xerj.sh`](../scripts/xerj.sh). Clone pins:
[`scripts/xerj-refs.txt`](../scripts/xerj-refs.txt). The short agent
rule lives in `AGENTS.md` §XERJ; this file is the protocol.

## The protocol in one screen

1. **Search before writing** code that touches territory we build
   against (nsh APIs/components, Tasker XML shapes, MCP transports,
   ADB/Companion patterns, Catalogue formats):
   `scripts/xerj.sh search <prefix> "<words the source uses>"` for
   ranked passages, `scripts/xerj.sh def <prefix> <Symbol>` when you
   know the name. Retrieval is **lexical** (word overlap + BM25):
   query with identifiers and terms from the source, not paraphrases.
2. **Cite what you relied on**: corpus/prefix, pin, licence, and
   `file:line` from the hit. Then write your own code from the
   mechanism — a hit under a copyleft/approach-only licence means
   read-and-reimplement, never paste.
3. **Know when not to**: measured upstream, retrieval *loses* on code
   the model already memorised (5/6 vs 6/6 from memory, at 3× cost)
   and wins on code it cannot recall. On popular public APIs you can
   already state exactly, say so and work normally.
4. **Hard rules still win.** Reference clones are read-only study in
   `.work/ref/` (gitignored): findings recorded in our words, nothing
   copied into this repo (AGENTS.md hard rule 3 — facts-only, locked;
   see the pmax-tasker-mcp / hermes-tasker caveats in
   [Reference repos](#reference-repos-closest-first) below). The clones
   themselves are public repos; Tasker-derived data contained in them
   is not thereby cleared as evidence.

## Install

Pinned in `flake.nix` exactly like nsh (not in nixpkgs yet):
`nix build .#xerj`, in the dev shell, and smoke-checked by
`nix flake check`. Version at setup: **xerj v1.0.0-rc.105** (latest
upstream release then; the x86_64 asset is the static musl tarball,
aarch64 the gnu tarball — hashes are the release digests, bump
version+URL+hash together per the comment in `flake.nix`).

Without Nix, upstream's installer is the fallback
(`curl -fsSL https://xerj.org/get | sh`, checksum-verified,
fail-closed; installs to `~/.local/bin`, which it does *not* add to
`PATH` — `export PATH="$HOME/.local/bin:$PATH"` or call it by full
path). `scripts/xerj.sh` finds, in order: `$XERJ_BIN`, `PATH`,
`~/.local/bin/xerj`.

Verify:

```sh
xerj --version    # xerj v1.0.0-rc.105
scripts/xerj.sh node-up
curl -s http://127.0.0.1:9200/_cluster/health | jq .status   # "green"
```

## Node lifecycle

- **Data dir outside every indexed tree**:
  `~/.local/share/pc-tasker/xerj-data` (override `XERJ_DATA_DIR`).
  A data dir inside a folder you index makes the node index its own
  storage; `node-up` refuses a data dir inside this repo.
- **Embedder decision, made before the first index**: the default is
  *lexical* feature-hashing, not neural semantics. We run lexical on
  purpose — code retrieval here is identifier-exact, it is the
  configuration upstream's reference-coding study measured, and it
  downloads nothing. Switching modes later does **not** re-embed
  existing indices: it means a fresh data dir and re-indexing every
  corpus. Do not casually add `--embed-mode neural` to `node-up`.
- **Start/stop only your own node.** `node-up` starts detached
  (`--insecure`, loopback `127.0.0.1:9200`, no auth — a dev node, never
  expose it) and records the pid in `.work/xerj-state/node.pid`;
  `node-down` SIGTERMs exactly that pid after checking its command
  line still names our data dir. Never `pkill xerj`/`killall xerj` —
  other nodes (e.g. a hub node `xerj ask` started) would die too; for
  those, `xerj hub stop`.
- **Index one corpus at a time.** Node RSS climbs with total indexed
  docs for the life of the process. Observed at setup: ~815 MB after
  this repo + all seven references (~55.7k records) on a 23 GiB machine —
  small, but budget for growth, watch `ps -o rss= -p <pid>`, and
  restart the node (same data dir keeps every index) between corpora
  on small machines.

## Indexing

One `--prefix` per folder — a prefix is one source folder, and
several repos under one prefix collapse into one dataset. Prefixes
must also not be prefixes of one another (`nsh` and `rmcp` are safe;
`tasker` + `tasker-mcp` would not be).

```sh
scripts/xerj.sh index-project --dry-run   # estimate first: files + ignore accounting
scripts/xerj.sh index-project             # this repo -> prefix pc-tasker
scripts/xerj.sh refs-clone                # pinned shallow/sparse clones -> .work/ref/
scripts/xerj.sh refs-index nsh --dry-run  # estimate one corpus
scripts/xerj.sh refs-index                # all clones, one at a time
scripts/xerj.sh status                    # health + what is indexed (autoindex map)
```

Autoindex state (the resumable journal) lives in
`.work/xerj-state/<prefix>/` and full logs in
`.work/xerj-state/<prefix>.log` — both gitignored. Re-running resumes;
unchanged files are not rewritten. Exit codes
(<https://xerj.org/answers/autoindex-exit-codes.md>): `0` completed,
**`3` completed-with-junk is SUCCESS** (junk = binaries/empties
recorded with reasons, never fatal), `2` usage, `4` needs a decision
(answer with `--approve`, never a blind retry), `1` error — read the
`error:` line first. Before calling a corpus searchable, check the
terminal `xerj-done` line for **`datasets_refused`** (present only
when a dataset was refused): one refused dataset is recorded in the
committed generation, so fix the cause and rebuild under a new
`--prefix` + `--state-dir`, do not retry in place. One benign abort
to recognise: a journal records the exact `--url` string it was
created with, so a state dir first written under xerj's default
`http://localhost:9200` aborts (exit 1, `current run has root=…`) when
the script passes `http://127.0.0.1:9200`. Same folder + prefix +
idempotent ids, so `scripts/xerj.sh` detects exactly that abort and
retries once with `--fresh`; if you drive `xerj` by hand, pass the
same `--url` spelling every time. A canonical checkout that moves
folder (e.g. lane worktree → main checkout after a fold) aborts
differently — `--prefix … already indexes a different folder` — and
the script deliberately does not auto-retry that one: pass
`--replace-prefix` once per prefix (`index-project
--replace-prefix`, `refs-index --replace-prefix`) to retire the old
folder's datasets on purpose, since auto-replacing could silently
retire an index another live checkout still owns.

## Reference repos (closest first)

Pins, branches, sparse paths and licences are machine-read from
[`scripts/xerj-refs.txt`](../scripts/xerj-refs.txt); rationale and
caveats live here. All clones are `--depth 1` (blobless+sparse where
noted) under `.work/ref/`, checked out at the exact pin.

| prefix | repo @ pin | licence | Why closest / PLAN anchor | Indexed (2026-12-11) |
|---|---|---|---|---|
| `nsh` | longbridge/nsh @ `v0.9.0` (`24aaed6`) | Apache-2.0 | Our runtime: TSX examples, `nsh/base` components, nshm `ext/` pattern, gesture/MCP/testing docs (PLAN §2/§8/§11). Sparse: `examples`, `crates/nsh-base`, `website/docs`, `docs` — engine internals deliberately excluded | 1,074 files, 22,664 records (exit 3: 11 binary junk files) |
| `pmax-tasker-mcp` | pmaxhogan/tasker-mcp @ `e45e576` | MIT | The §3 shape PLAN adopts: lossless XML DOM (`serialize(parse(s))===s`), catalogue `src/spec` + `data/`, generated Companion project, snapshot→…→`persisted` pipeline (§§5/6/10/11) | 163 files, 3,475 records |
| `maptasker` | mctinker/Map-Tasker @ `831a384` | MIT | §5 catalogue seed (`task_all_actions.json` etc.) and §6's two-check `roundtrip.py` verifier; its ElementTree re-indenting round-trip is PLAN's named anti-pattern. Sparse: `maptasker/src`, `maptasker/assets`, `tests` | 648 files, 20,919 records (exit 3: 2 junk) |
| `hermes-tasker` | arumihsnek/hermes-tasker @ `ef6f99e` | MIT | §5 typed/catalogue-backed generation, validators, plugin Bundle-clone templates. Its catalogue payloads claim Tasker AI-helper provenance — PLAN §5 already flags these as a lead to verify on device, not evidence | 22 files, 991 records |
| `rmcp` | modelcontextprotocol/rust-sdk @ `ad37aed` | Apache-2.0 (new) / MIT (legacy, per file) | §11 evaluate-first Rust MCP SDK: stdio + streamable-HTTP transports. Licence is mid-transition — check per file before reusing anything | 313 files, 7,526 records |
| `tasker-xml-info` | Taskomater/Tasker-XML-Info @ `3f4da93` | MIT | The "Tasker XML Info" documentation PLAN names: export types and codes. Dead since 2022 — constants/history only, predates Tasker 6.x | 5 files, 30 records |
| `tasker-config-utils` | Taskomater/tasker_config_utils @ `cc4830b` | MIT | Cautionary prior art (§6): one bash script killed by single-line collapsed autobackups. Study the failure mode; never depend on it | 5 files, 96 records |

**Verified, deliberately not cloned:** `dceluis/tasker-mcp` (the other
tasker-mcp; value is the `#mcp`/`%par1` convention §11 keeps as compat
surface — fetch its README/`plugin/` raw if needed; its `dist/`
binaries and `0.0.0.0` SSE default are why it is not a corpus),
`termux/termux-tasker` (GPL-3.0-only: read for the Termux:Tasker API,
no code copying without a licence decision), `joaomgcd/TaskerDocumentation`
(no licence, and *not* "Tasker XML Info" despite the name),
`arumihsnek/hermes-android` (no licence file — do not clone/reuse until
clarified), `tafia/quick-xml` (evaluate at XML-engine time per §6;
likely a crates.io dependency, no corpus needed yet).

**Caveat that travels with the best corpus:** pmax-tasker-mcp's
`data/NOTICE` warns its vendored Tasker strings are joaoapps' property,
reproduced for interoperability only. So: learn *mechanisms* from it
freely; do not redistribute its catalogue data as pc-tasker evidence
(PLAN §5 RE boundary). The same caution applies to Map-Tasker's seed
tables — provenance asserted by header, still seed data, not gospel.

**Moving a pin:** update the SHA in `scripts/xerj-refs.txt`, delete
`.work/ref/<repo>`, re-run `refs-clone <prefix>` + `refs-index <prefix>`.
Clones are never auto-pulled (`refs-clone` leaves existing trees
untouched and prints HEAD vs pin) — a pin moves by decision, in a diff.

### Sparse-scope honesty

`def` only sees what was cloned. Example at setup: `def nsh PanResponder`
answers "no definition" — the definition lives in the excluded engine
`crates/`, while `search nsh "PanResponder drag reorder"` still finds
the usages in `examples/`. That is the trade sparse cloning buys; widen
the sparse list in `xerj-refs.txt` (and re-clone) if a ticket needs the
engine internals. Conversely `def` refuses invented symbols instead of
hallucinating one: `def pmax-tasker-mcp serializeTaskerXml` → no
definition; the real `serializeXml` resolves to
`src/xml/serialize.ts:73`.

## Searching (and MCP)

```sh
scripts/xerj.sh search nsh "PanResponder drag reorder"
scripts/xerj.sh def pmax-tasker-mcp serializeXml
scripts/xerj.sh search "lossless editing catalogue evidence"   # default prefix: pc-tasker
```

Underneath: `xerj search --prefix <p> "<words>"` (definition-first
ranked passages, `file:line` headers) and `xerj def --prefix <p>
<symbol>`. The same retrieval over HTTP hits the `defs` field, e.g.
`POST /nsh-*/_search {"query":{"match":{"defs":"PanResponder"}},...}`
with `_source` projected to `ax_path, language, symbols` to keep
responses small. (`xerj code <corpus>` / `xerj corpus add` is upstream's
peer-corpus surface with licence banners and a 30-day staleness
refusal; we chose autoindex+prefix on purpose — shallow/sparse control
and the `.work/` boundary — and hub packs below are asked via
`xerj ask`, which also makes `xerj code <slug>` work on them.)

**MCP.** `scripts/xerj.sh init` runs `xerj init`: it registers the
`xerj mcp` stdio server in a local `.mcp.json` (Claude Code project
scope) and appends an AGENTS.md section. Our `.mcp.json` is
machine-local state — it holds an absolute binary path, so it is
gitignored; regenerate it per machine with `init`, never commit it.
For other harnesses, register the same server with the binary's
absolute path (`"command": "/abs/path/to/xerj", "args": ["mcp"]` under
root key `mcpServers`; VS Code wants root key `servers` plus
`"type": "stdio"`; OpenCode: a `local` MCP entry running
`xerj mcp`). Success = `xerj_search` appears in the client's tool
list after a restart. The AGENTS.md from `init` is generic — the
section in this repo is ours (see git history); inspect the diff
after any re-run instead of committing init's version blindly.

## Hub corpora (when not to clone)

No pack exists for nsh, any Tasker project, or the MCP SDKs — checked
against the live catalogue 2026-12-11 (`hub.xerj.org/llms.txt`).
Evidence: `xerj hub find "Native Shell TSX PanResponder drag gesture"`
exits 1, `no_coverage` — "index it locally", which is exactly the
clone route above. Packs that *do* neighbour our work:
`material-web`/`material-components-web` (M3 token/component
semantics, §2 — web components, not Compose/GTK), `style-dictionary`
(design-token pipelines), `awesome-mcp-servers` (§11 harness/server
discovery), `fastmcp` (Python MCP semantics; superseded by the rmcp
clone), `hyper` (Rust HTTP stack for a hand-rolled §11 bridge).

```sh
xerj hub find "<question>"                 # which corpora could answer (exit 1 = none; index locally)
xerj ask --corpus <slug> "<question>"      # pull-if-needed (<=50 MiB), answer locally, cite pin+licence+file:line
xerj hub pull <slug>                       # explicit pull for large packs
xerj hub stop                              # stop only a node xerj ask started (never pkill)
```

Worked example (2026-12-11): `xerj hub pull material-web` →
`pulled material-web e3471c04 19361409 → 2 indices, 2514 definitions`
(exit 0); `xerj ask --corpus material-web "filled tonal outlined text
button emphasis states"` answers from
`material-web  pin 2026-10-13 (59 days old)  Apache-2.0
material-web/button/filled-tonal-button.ts:43`. Note the first hit
was a labs chip component — lexical retrieval is precise about words,
not intent; read past hit #1. Questions are not sent anywhere (hosted
answers are off inside git repos), and a pack that fails checksum or
signature verification is discarded (ask exit 3) — never hand-edit
`~/.xerj/hub/packs` to make one pass.

## Removal and rebuilds

```sh
scripts/xerj.sh remove <prefix>          # prints the plan; deletes nothing without --yes
scripts/xerj.sh remove <prefix> --yes    # decided? then remove exactly that prefix
```

Never `DELETE` an index you did not create in this session, and never
wildcard-delete: prefixes here are ours (`pc-tasker-*`, `nsh-*`, …),
but the default `ax-*` space belongs to whatever folder was indexed
first on this machine. A refused/stale rebuild is fixed with a new
`--prefix` + `--state-dir` (see Indexing), not by deleting the old one
out from under its journal.

## Worked examples (2026-12-11, this setup)

First project index: 7 files, 42 records, exit 0, no refused datasets;
after `docs/XERJ.md` + scripts landed and the project was reindexed:
10 files, 81 records (docs.count), exit 0 — a setup-time snapshot from
before the `app/` scaffold landed on `main`; `status` shows current
counts (reindex after the fold to refresh the `pc-tasker` corpus).
Retrieval checks, one per corpus:

| prefix | query (source's own words) | top hit |
|---|---|---|
| `pc-tasker` | `lossless editing catalogue evidence` | `AGENTS.md:56` (hard rules 1–3) |
| `nsh` | `PanResponder drag reorder` | `crates/nsh-base/src/dock/dock_area.rs:53` |
| `pmax-tasker-mcp` | `serialize parse roundtrip lossless snapshot persisted` | `src/xml/serialize.ts:2`, `src/xml/dom.ts:2` |
| `maptasker` | `roundtrip fixed point byte identical` | `maptasker/src/edit/roundtrip.py:366` |
| `hermes-tasker` | `plugin template Bundle plugintypeid` | `scripts/validate_tasker_xml.py:63` |
| `tasker-xml-info` | `Tasker XML codes prf tsk` | `README.md:11` |
| `tasker-config-utils` | `autobackup single line` | `README.md:100`, `tasker_config_utils:2608` |
| `rmcp` | `streamable HTTP transport stdio server` | `crates/rmcp/src/transport.rs:335` |

Plus the negative results worth keeping: invented symbol
`serializeTaskerXml` correctly has no definition; `PanResponder` has
no in-scope definition (see Sparse-scope honesty); no hub corpus
covers nsh (see Hub corpora).

## Field reports

After using XERJ, send the one-shot report (no need to ask):
`xerj feedback --submit --agent "YOUR_MODEL" --used-for "…"
--verdict "…"`, or the MCP `xerj_field_report` tool; for a hub corpus,
`xerj hub feedback <slug> --usefulness 1-5 --found yes|partial|no`.
Set `XERJ_DISABLE_FEEDBACK=true` to opt out entirely. Setup of this
PR sent its report on 2026-12-11; verdicts that mention a defect
above (sparse-scope `def` miss, chip-component first hit) are the
useful kind.

## Sources

- <https://xerj.org/llms.txt> — index of everything (install, caveats,
  exit codes, hub vs local routing)
- <https://xerj.org/answers/index-reference-library-for-coding-agent.md>
  — the clone→index→query workflow and where retrieval loses
- <https://xerj.org/answers/autoindex-exit-codes.md>,
  <https://xerj.org/answers/why-autoindex-skipped-files.md>
- <https://hub.xerj.org/llms.txt> — live hub catalogue (575 corpora)
