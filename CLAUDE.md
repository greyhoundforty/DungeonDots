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

What is in flight changes often, so don't trust a status written here. To get oriented:

```sh
bd prime && bd ready                  # live task state
git fetch origin && git log --oneline -5 origin/main
gh pr list                            # open PRs
git worktree list                     # the main checkout, plus any session worktrees
```

In the main checkout run `git pull --ff-only` (it can be many commits behind). In a new worktree, answer mise's trust prompt and
run `mise run gen` before building. `ROADMAP.md` ends with "Ideas for next"; turn one into a bead with `bd create` before
starting it.
