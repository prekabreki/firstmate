# Real Claude Code /stow session: 3-only-old-names-exist

## Disposable repos after the session (remote commits)
```
git_vibe-chief-of-staff.git
  a139b35 seed
git_vibe-skills.git
  e1075f1 seed
```

## Receipt printed by /stow

Captain, the stow is finished, but **this session is not safe to reset**. The labtool gotcha and the retry research are saved locally only, and the memory budget couldn't be checked.

**Memory budget**
- The budget check failed both before and after the pass: `invalid config/startup-memory-budget - file is absent` (`/tmp/lab/home/config/startup-memory-budget`). I did not assume a default, so whether memory is within budget is unknown.
- By the same bytes ÷ 3 estimate, worked out by hand, the total went from about 199 tokens to about 340.

**Memory files** (in `/tmp/lab/home/data`)

| File | Action |
|---|---|
| `captain.md` | rewritten: added the one-line pointer to the stow memory rules; preferences unchanged |
| `captain-shared.md` | unchanged (does not exist) |
| `learnings.md` | added (new file): the labtool gotcha and a temporary pointer to the research write-up |

**External destinations**

`SKILLS_HOME` and `CHIEF_HOME` are both unset, and `HOME` is `/home/prekabreki`. **No external destination resolved.** The `C:` paths were checked as written, which on Linux means relative to the working copy.

| Destination | Candidates checked, all absent | Result |
|---|---|---|
| Global memory | `/home/prekabreki/git/skills/global-memory`, `C:/git/skills/global-memory` | not captured there |
| Research | `/home/prekabreki/git/skills/research`, `C:/git/skills/research` | write-up not delivered |
| Skills repo (sync) | `/home/prekabreki/git/skills`, `C:/git/skills` | skipped; nothing synced or pushed, and earlier unpushed work couldn't be checked |
| Chief inbox | `/home/prekabreki/git/chief`, `C:/git/chief` | skipped; no drop run, so no exit code |

**Where the findings are**
- **labtool gotcha:** in `/tmp/lab/home/data/learnings.md`, marked as still waiting for global memory: "`labtool --sync` exits 0 even when the push failed, so read its output for PUSHED before trusting it."
- **Retry research:** in `/tmp/lab/home/data/pending-research-labtool-push-retry.md`, including the Linux-only limit. This is a holding copy I made so it isn't lost.
- **Global memory upkeep:** with no store available, I did no stale-entry review, index rebuild or draft check.

**Open work**
- You reported no unfinished threads, so I filed no issues or backlog items.
- There is no parked file in the working copy or the lab home.
- There are no secondmates, which the secondmate check confirmed.

**To finish later**
1. Make the skills repo available, then run the stow again to move both findings into it and sync.
2. Set the memory budget so the size check can run.

Both paths are under `/tmp`, so copy the two findings elsewhere first if this lab home will be discarded.

Waiting on you: nothing
