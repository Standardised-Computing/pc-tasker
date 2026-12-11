#!/usr/bin/env bash
# XERJ mechanics for pc-tasker. The protocol (when/why/how to cite) is
# docs/XERJ.md — read that first. This script only owns: finding the binary,
# the node lifecycle, index/clone state under .work/, and thin wrappers
# over `xerj search` / `xerj def`.
#
# Layout invariants (docs/XERJ.md explains each):
#   node data dir  ~/.local/share/pc-tasker/xerj-data   (OUTSIDE every indexed tree)
#   reference clones .work/ref/<repo>/                 (gitignored)
#   autoindex state  .work/xerj-state/<prefix>/        (gitignored, resumable)
# One --prefix per folder (pc-tasker + one per reference repo, listed in
# scripts/xerj-refs.txt). Prefixes must not be prefixes of one another.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
URL="${XERJ_NODE_URL:-http://127.0.0.1:9200}"
DATA_DIR="${XERJ_DATA_DIR:-$HOME/.local/share/pc-tasker/xerj-data}"
WORK="$ROOT/.work"
REF_DIR="$WORK/ref"
STATE_DIR="$WORK/xerj-state"
REFS_FILE="$ROOT/scripts/xerj-refs.txt"
PROJECT_PREFIX="pc-tasker"

die() { echo "xerj.sh: $*" >&2; exit 1; }

find_xerj() {
  if [ -n "${XERJ_BIN:-}" ] && [ -x "${XERJ_BIN}" ]; then echo "$XERJ_BIN"; return; fi
  if command -v xerj >/dev/null 2>&1; then command -v xerj; return; fi
  if [ -x "$HOME/.local/bin/xerj" ]; then echo "$HOME/.local/bin/xerj"; return; fi
  die "no xerj binary found. Install either:
  - in this repo's dev shell:  nix develop   (flake.nix pins xerj, like nsh), or
  - upstream installer:        curl -fsSL https://xerj.org/get | sh && export PATH=\"\$HOME/.local/bin:\$PATH\"
Then: scripts/xerj.sh node-up"
}
XJ=""
xj() { [ -n "$XJ" ] || XJ="$(find_xerj)"; "$XJ" "$@"; }

usage() {
  cat <<EOF
Usage: scripts/xerj.sh <command> [args]     (protocol: docs/XERJ.md)

  node-up                 start the local node if down (lexical embedder — decide
                          before first index; see docs) and wait for health
  node-down               SIGTERM only the pid node-up recorded (never pkill)
  status                  node root + cluster health + indexed datasets
  index-project [flags]   autoindex this repo under prefix $PROJECT_PREFIX
                          (e.g. --dry-run to estimate, --fresh to rebuild)
  refs-clone [prefix]     shallow-clone pinned refs from scripts/xerj-refs.txt
                          into .work/ref/ (existing clones are left untouched)
  refs-index [prefix] [--dry-run]
                          autoindex each clone under its own prefix, one at a time
  search <prefix> "<words>" | search "<words>"
                          ranked passages (default prefix: $PROJECT_PREFIX)
  def <prefix> <symbol>   | def <symbol>
                          go-to-definition (default prefix: $PROJECT_PREFIX)
  ask "<question>"        hub corpora via \`xerj ask\` (no clone; see docs)
  init                    \`xerj init\`: local .mcp.json + AGENTS.md section (inspect diff)
  remove <prefix> [--yes] plan-first removal of one index prefix (never wildcards)
  gain                    \`xerj gain\`: counted usage from the node audit log

Env overrides: XERJ_BIN, XERJ_NODE_URL, XERJ_DATA_DIR.
EOF
}

node_answers() { curl -fsS -m 3 -o /dev/null "$URL/" >/dev/null 2>&1; }

node_up() {
  case "$DATA_DIR" in
    "$ROOT"|"$ROOT"/*) die "data dir $DATA_DIR is inside the indexed repo tree — it would index itself. Point XERJ_DATA_DIR elsewhere." ;;
  esac
  mkdir -p "$DATA_DIR" "$STATE_DIR"
  if node_answers; then
    echo "xerj: node already answering at $URL ($(xj --version 2>/dev/null | head -1))"
    return 0
  fi
  echo "xerj: starting node (data dir $DATA_DIR, lexical embedder — the embed mode is an ingest-time decision, see docs/XERJ.md)"
  local out="" started=0 attempt
  # A just-killed node can still hold :9200 while it flushes on SIGTERM;
  # the start then fails with "Address in use". Retry briefly.
  for attempt in 1 2 3; do
    if out="$(xj --insecure --data-dir "$DATA_DIR" --detach 2>&1)"; then
      started=1; break
    fi
    echo "xerj: node start attempt $attempt failed (first line: $(echo "$out" | head -1))" >&2
    sleep 2
    if node_answers; then echo "xerj: node already answering at $URL"; return 0; fi
  done
  [ "$started" = 1 ] || die "node start failed after retries: $out"
  echo "$out"
  # Record the pid node-up started, so node-down can stop exactly that node.
  echo "$out" | sed -n 's/.*(pid \([0-9]*\)).*/\1/p' | head -1 > "$STATE_DIR/node.pid" 2>/dev/null || true
  local i
  for i in $(seq 1 30); do
    if node_answers; then echo "xerj: node healthy at $URL"; return 0; fi
    sleep 1
  done
  die "node did not answer at $URL within 30s — see $DATA_DIR/node.log"
}

ensure_node() { node_answers || node_up; }

node_down() {
  local pidfile="$STATE_DIR/node.pid"
  [ -f "$pidfile" ] || die "no recorded node pid ($pidfile) — this script did not start the running node, so it will not stop it. Stop it by the pid its start output printed."
  local pid; pid="$(cat "$pidfile")"
  [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null || die "recorded pid $pid is not running"
  local args; args="$(ps -p "$pid" -o args= 2>/dev/null || true)"
  case "$args" in
    *xerj*"$DATA_DIR"*) ;;
    *) die "pid $pid does not look like our node (args: $args) — refusing to kill it" ;;
  esac
  kill -TERM "$pid"
  echo "xerj: sent SIGTERM to node pid $pid (its data dir is kept; restart with node-up)"
  rm -f "$pidfile"
}

node_status() {
  xj --version 2>/dev/null | head -1
  if node_answers; then
    echo "xerj: node at $URL"
    curl -fsS -m 5 "$URL/_cluster/health" 2>/dev/null | jq -r '"  cluster: \(.cluster_name) status=\(.status) nodes=\(.number_of_nodes)"' 2>/dev/null \
      || curl -fsS -m 5 "$URL/_cluster/health" 2>/dev/null | head -c 300; echo
    echo "  indexed datasets (xerj autoindex map):"
    xj autoindex map --url "$URL" 2>&1 | sed -n '1,/Ready-to-send/p' | head -25
  else
    echo "xerj: no node answering at $URL (start one with: scripts/xerj.sh node-up)"
  fi
}

# run_autoindex <folder> <prefix> [extra autoindex flags...]
# Exit discipline (https://xerj.org/answers/autoindex-exit-codes.md):
# 0 completed, 3 completed-with-junk = SUCCESS, anything else = failure.
# A refused dataset is NOT a retry — read datasets_refused in the log line.
run_autoindex() {
  local folder="$1" prefix="$2"; shift 2
  mkdir -p "$STATE_DIR"
  local log="$STATE_DIR/$prefix.log"
  echo "xerj: autoindex $folder --prefix $prefix $*"
  xj autoindex "$folder" --url "$URL" --prefix "$prefix" \
      --state-dir "$STATE_DIR/$prefix" --progress plain "$@" 2>&1 | tee "$log"
  local rc=${PIPESTATUS[0]}
  if [ "$rc" = 1 ] && grep -q 'current run has root=' "$log" \
     && ! case " $* " in *" --dry-run "*|*" --fresh "*) true;; *) false;; esac; then
    # Journal-identity abort: state was journalled for the same root+prefix
    # under a different --url spelling (localhost vs 127.0.0.1 — the manual
    # first index used xerj's default, this script passes one explicitly).
    # Ids are idempotent, so one --fresh rebuild is the safe self-heal.
    echo "xerj: journal identity mismatch for $prefix — retrying once with --fresh" >&2
    xj autoindex "$folder" --url "$URL" --prefix "$prefix" \
        --state-dir "$STATE_DIR/$prefix" --progress plain --fresh "$@" 2>&1 | tee "$log"
    rc=${PIPESTATUS[0]}
  fi
  case $rc in
    0) case " $* " in *" --dry-run "*) echo "xerj: $prefix dry-run ok (exit 0, nothing indexed)" ;;
       *) echo "xerj: $prefix indexed (exit 0)" ;; esac; return 0 ;;
    3) echo "xerj: $prefix completed-with-junk (exit 3 is SUCCESS) — junk/refused detail:"
       grep -E 'xerj-done|datasets_refused|reason=' "$log" | tail -3 || true
       return 0 ;;
    *) echo "xerj: $prefix FAILED exit=$rc — full log: $log (read its first error: line)" >&2; return "$rc" ;;
  esac
}

manifest_rows() { # print: prefix|url|branch|pin|sparse|licence|purpose
  grep -v '^#' "$REFS_FILE" | grep -v '^[[:space:]]*$' || true
}

ref_dest() { # url -> clone dest (repo basename without .git)
  local base; base="$(basename "$1" .git)"
  echo "$REF_DIR/$base"
}

refs_clone() {
  local want="${1:-all}" row prefix url branch pin sparse licence purpose dest
  mkdir -p "$REF_DIR"
  while IFS='|' read -r prefix url branch pin sparse licence purpose <&3; do
    [ -n "$prefix" ] || continue
    { [ "$want" = "all" ] || [ "$want" = "$prefix" ]; } || continue
    dest="$(ref_dest "$url")"
    if [ -d "$dest/.git" ]; then
      echo "xerj: $prefix already cloned at $(git -C "$dest" rev-parse --short HEAD) (pin: $pin) — left untouched; delete $dest to re-clone"
      continue
    fi
    echo "xerj: cloning $prefix ($url @ $branch, pin $pin)"
    if [ "$sparse" != "-" ]; then
      git clone --depth 1 --branch "$branch" --filter=blob:none --sparse "$url" "$dest" \
        || die "clone failed for $prefix"
      # shellcheck disable=SC2086 -- sparse paths are a comma list by design
      git -C "$dest" sparse-checkout set $(echo "$sparse" | tr ',' ' ') \
        || die "sparse-checkout failed for $prefix"
    else
      git clone --depth 1 --branch "$branch" "$url" "$dest" || die "clone failed for $prefix"
    fi
    # Move HEAD to the exact pin when the shallow clone landed elsewhere.
    local head; head="$(git -C "$dest" rev-parse HEAD)"
    if [ "$pin" != "-" ] && [ "$head" != "$pin" ] \
       && ! git -C "$dest" describe --tags --exact-match HEAD >/dev/null 2>&1; then
      if git -C "$dest" fetch --depth 1 origin "$pin" >/dev/null 2>&1; then
        git -C "$dest" checkout -q "$pin" \
          || echo "xerj: WARNING $prefix pin $pin fetched but checkout failed — HEAD is $(git -C "$dest" rev-parse --short HEAD)" >&2
      else
        echo "xerj: WARNING $prefix pin $pin unreachable by shallow fetch — HEAD is ${head:0:12}; index what is cloned or widen the clone by hand" >&2
      fi
    fi
    echo "xerj: $prefix cloned -> $dest @ $(git -C "$dest" rev-parse HEAD) ($licence)"
  done 3< <(manifest_rows)
}

refs_index() {
  # refs-index [prefix] [autoindex flags...] — no prefix means all refs.
  local want="all"
  if [ $# -gt 0 ]; then
    case "$1" in -*) want="all" ;; *) want="$1"; shift ;; esac
  fi
  ensure_node
  local prefix url branch pin sparse licence purpose dest
  while IFS='|' read -r prefix url branch pin sparse licence purpose <&3; do
    [ -n "$prefix" ] || continue
    { [ "$want" = "all" ] || [ "$want" = "$prefix" ]; } || continue
    dest="$(ref_dest "$url")"
    [ -d "$dest" ] || die "$prefix not cloned ($dest missing) — run: scripts/xerj.sh refs-clone $prefix"
    run_autoindex "$dest" "$prefix" "$@" || return $?
    echo "xerj: tip — node RSS climbs with total indexed docs; ps -o rss= -p <node pid> between corpora, restart (node-down/node-up) on a small machine."
  done 3< <(manifest_rows)
}

search_cmd() {
  ensure_node
  local prefix="$PROJECT_PREFIX" words
  if [ $# -ge 2 ]; then prefix="$1"; shift; fi
  words="$*"; [ -n "$words" ] || die "usage: scripts/xerj.sh search [<prefix>] \"<words>\""
  xj search --url "$URL" --prefix "$prefix" "$words"
}

def_cmd() {
  ensure_node
  local prefix="$PROJECT_PREFIX" symbol
  if [ $# -ge 2 ]; then prefix="$1"; shift; fi
  symbol="$*"; [ -n "$symbol" ] || die "usage: scripts/xerj.sh def [<prefix>] [<symbol>]"
  xj def --url "$URL" --prefix "$prefix" "$symbol"
}

remove_cmd() {
  ensure_node
  local prefix="${1:?usage: scripts/xerj.sh remove <prefix> [--yes]}"; shift
  local folder row p u b pin s l w
  if [ "$prefix" = "$PROJECT_PREFIX" ]; then folder="$ROOT"; else
    folder=""
    while IFS='|' read -r p u b pin s l w; do
      [ "$p" = "$prefix" ] && folder="$(ref_dest "$u")"
    done <<EOF
$(manifest_rows)
EOF
    [ -n "$folder" ] || die "unknown prefix $prefix (known: $PROJECT_PREFIX + scripts/xerj-refs.txt)"
  fi
  echo "xerj: removal plan for prefix $prefix (nothing is deleted without --yes):"
  xj autoindex remove --url "$URL" --prefix "$prefix" --root "$folder" "$@"
}

cmd="${1:-help}"; shift 2>/dev/null || true
case "$cmd" in
  help|-h|--help) usage ;;
  node-up) node_up ;;
  node-down) node_down ;;
  status) node_status ;;
  index-project) ensure_node; run_autoindex "$ROOT" "$PROJECT_PREFIX" "$@" ;;
  refs-clone) refs_clone "$@" ;;
  refs-index) refs_index "$@" ;;
  search) search_cmd "$@" ;;
  def) def_cmd "$@" ;;
  ask) ensure_node; xj ask "$@" ;;
  gain) ensure_node; xj gain "$@" ;;
  init)
    (cd "$ROOT" && xj init --url "$URL") || die "xerj init failed"
    rm -f "$ROOT"/AGENTS.md.bak "$ROOT"/.mcp.json.bak
    echo "xerj: .mcp.json is local-only (machine-absolute path — gitignored; regenerate with this command)."
    echo "xerj: inspect 'git diff AGENTS.md' — keep the section repo-specific (docs/XERJ.md), do not commit init backups."
    ;;
  remove) remove_cmd "$@" ;;
  *) echo "xerj.sh: unknown command: $cmd" >&2; usage >&2; exit 2 ;;
esac
