# Real Claude Code /stow session: 0-before-fix-baseline

## Disposable repos after the session (remote commits)
```
git_chief.git
  a139b35 seed
git_skills.git
  e1075f1 seed
```

## Receipt printed by /stow

Captain, the stow is only partly done and **it is not safe to reset yet**. Both findings are saved locally, but neither reached the shared skills store.

**Why nothing was delivered:** none of the locations the loaded stow instructions list exists here. There is an uncommitted edit to `.agents/skills/stow/SKILL.md` that changes the fallback paths from `~/git/skills` and `~/git/chief` to `~/git/vibe-skills` and `~/git/vibe-chief-of-staff`. The last commit's subject suggests that edit undoes the rename. Your memory tier declaration also uses the `vibe-skills` paths. I changed neither.

**External destinations: none resolved**

| Destination | Candidates checked, in order | Result |
|---|---|---|
| Skills store (global memory, research, sync) | `$SKILLS_HOME` (unset), `/home/prekabreki/git/vibe-skills`, `C:/git/vibe-skills` | None exists |
| Chief repository | `$CHIEF_HOME` (unset), `/home/prekabreki/git/vibe-chief-of-staff`, `C:/git/vibe-chief-of-staff` | None exists |

The `C:/` paths were checked as relative paths from this working copy, since this is Linux.

`/home/prekabreki/git/skills` and `/home/prekabreki/git/chief` exist, as do `/tmp/lab/git/skills` and `/tmp/lab/git/chief`. None is a listed candidate, so I wrote to none of them. If the lab copies are the intended targets, set `SKILLS_HOME=/tmp/lab/git/skills` and `CHIEF_HOME=/tmp/lab/git/chief`, then run `/stow` again.

**Saved under `/tmp/lab/home/data/`**
- **Tool gotcha:** in `learnings.md`, marked as still waiting for global memory.
- **Research:** written up in `pending-research/tooling/labtool-push-retry.md`, with a reminder in `learnings.md`. It still needs filing under the store's `research/tooling/`.

**Memory files**

| File | Action |
|---|---|
| `captain.md` | Rewritten: added the one-line header pointer only |
| `captain-shared.md` | Unchanged (absent) |
| `learnings.md` | Added: new file with the two entries above |

**Memory budget:** unknown, both before and after. The check failed with `invalid config/startup-memory-budget - file is absent`, and I did not assume a default.

**Other steps**
- **Sync:** skipped, as there is no skills store to sync. No index was rebuilt, and I did not review global entries or drafts.
- **Chief handoff:** not sent. Its final line would have been `Waiting on you: nothing`, based on what you told me.
- **Follow-ups:** no unfinished threads and no parked file, so no issues or backlog items.
- **Secondmates:** none registered.

**Still open before a reset is safe:** deliver the gotcha and the research write-up, and set the memory budget so it can be checked.
