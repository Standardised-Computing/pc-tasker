# AGENTS.md — docs/

Parent contract: [`../AGENTS.md`](../AGENTS.md) (repo-wide rail). Read the
chain root → `docs/` before editing.

## Purpose

- Durable planning documentation for pc-tasker.
- Currently two files: `PLAN.md`, the implementation plan an agent
  follows after the wayfinder map closes, and `XERJ.md`, the
  reference-coding protocol (mechanics owned by `scripts/`).

## Ownership

- Owns: `PLAN.md`, `XERJ.md`, and any future durable docs added under
  `docs/` (architecture notes, catalogue guides — see `PLAN.md` §3
  repo layout).
- Does not own: domain vocabulary (`../CONTEXT.md`), agent working
  rules (`../AGENTS.md`), or the live ticket graph (GitHub issue #1,
  the wayfinder map). Those stay root-owned.

## Local Contracts

- The map governs: read GitHub issue #1, `../AGENTS.md`, and
  `../CONTEXT.md` before writing code or revising the plan
  (`PLAN.md` header, §14).
- Ticket wins over plan: if a closed ticket decision contradicts
  `PLAN.md`, update `PLAN.md` in the same change and say so
  (root Hard rule 7).
- Use `CONTEXT.md` terms exactly (Catalogue, Companion, Deployment,
  Round-trip, Script, three levels of Verification) — never synonyms.
- Verification claims in these docs stay labelled by level, Tasker
  version, and evidence (root Hard rule 4).

## Work Guidance

- Keep the plan as stable contracts and settled decisions, not a diary:
  record what is decided, what is still open (and which ticket owns it),
  and mark superseded text for removal rather than narrating history.
- `PLAN.md` §14 lists the implementing agent's rules; keep them in sync
  with the root Hard rules when either changes.

## Verification

- (None yet — no automated docs check exists; update this section when
  one is added.)

## Child DOX Index

- (None — leaf doc; `PLAN.md` is owned directly above.)
