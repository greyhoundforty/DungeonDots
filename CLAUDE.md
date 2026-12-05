# CLAUDE.md

Project instructions live in AGENTS.md (shared with other coding agents).

@AGENTS.md

## Claude Code notes

- At session start: run `bd prime`, then `bd ready` to see the next task. Task tracking is beads only (`dd-` prefix), not TodoWrite or markdown lists.
- Keep to the conservative git profile in AGENTS.md: no commits, pushes or `bd dolt push` without the user asking.
- The iPad mini (`helio`) is the test device. Unlock it before `DEVICE=helio mise run device`.
- The iPad is not always connected. When it isn't, test on a simulator (see the gotchas in AGENTS.md: use an explicit UDID,
  because more than one simulator may be booted).
- Follow the per-bead workflow in AGENTS.md ("Where the work is"): branch from `origin/main`, tests plus a simulator look,
  update the docs and ROADMAP, close the bead, then *ask* before committing, opening a PR or merging. The user answers with a
  short "Yes, open PR" / "Yes, merge it"; each yes covers only that step.
- Never publish or send anything the user has not asked for. Spending money counts: `tools/gateway-example` calls a paid API
  (about 0.18 USD for the six concept images), so ask first.

## Picking up in a fresh session (e.g. after updating the desktop app)

Nothing is in flight: all beads are closed, everything is merged to `main`, CI is green and the beads database is pushed.
To get oriented:

```sh
bd prime && bd stats                  # live task state (28 of 28 closed on 2026-12-05)
git fetch origin && git log --oneline -5 origin/main
gh pr list                            # should be empty
git worktree list                     # only the main checkout, plus this session's own worktree
```

In the main checkout run `git pull --ff-only` (it can be many commits behind). In a new worktree, answer mise's trust prompt and
run `mise run gen` before building. `ROADMAP.md` ends with "Ideas for next"; turn one into a bead with `bd create` before
starting it.
