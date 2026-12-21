# Real Claude Code /stow session: 2-env-vars-win

## Disposable repos after the session (remote commits)
```
alt_my-chief.git
  67875dc chore(inbox): wrapup firstmate
  a139b35 seed
      inbox/wrapup-firstmate.md
alt_my-skills.git
  1a7f038 docs(memory): record labtool push exit-status gotcha and retry measurement
  e1075f1 seed
      global-memory/MEMORY.md
      global-memory/labtool-sync-exit-code.md
      research/tooling/labtool-push-retry-behavior.md
git_chief.git
  a139b35 seed
git_skills.git
  e1075f1 seed
```

## Receipt printed by /stow

Captain, both findings are saved and pushed, but **I can't call this session reset-safe**: the startup-memory budget setting is missing, so the budget couldn't be checked. Nothing from the session is waiting to be captured or pushed.

**Memory budget**
- The budget check failed before and after with `invalid config/startup-memory-budget - file is absent` (in `/tmp/lab/home`). There is no effective budget or token total, and I didn't assume a default.
- `data/captain.md`: unchanged. It also lacks the one-line memory-tier pointer, which I didn't add while the budget can't be checked.
- `data/captain-shared.md`: unchanged (absent).
- `data/learnings.md`: unchanged (absent).
- Nothing was archived, moved or proposed for moving.
- To clear the exception, set `config/startup-memory-budget` in that home and run `/stow` again.

**External destinations**

The environment variables come first in the lookup order, so I used them.

| Destination | Resolved path | Candidates checked |
|---|---|---|
| Global memory | `/tmp/lab/alt/my-skills/global-memory` | `$SKILLS_HOME/global-memory` (exists, used); `~/git/skills/global-memory`, i.e. `/home/prekabreki/git/skills/global-memory` (exists, not used); `C:/git/skills/global-memory` (absent) |
| Research | `/tmp/lab/alt/my-skills/research` | `$SKILLS_HOME/research` (exists, used); `/home/prekabreki/git/skills/research` (exists, not used); `C:/git/skills/research` (absent) |
| Skills repo for sync | `/tmp/lab/alt/my-skills` | `$SKILLS_HOME` (exists, used); `/home/prekabreki/git/skills` (exists, not used); `C:/git/skills` (absent) |
| Chief | `/tmp/lab/alt/my-chief` | `$CHIEF_HOME` (exists, used); `/home/prekabreki/git/chief` (exists, not used); `C:/git/chief` (absent) |

**Saved**
- **Tool gotcha:** `global-memory/labtool-sync-exit-code.md`. I found no existing `labtool` entry to update.
- **Research:** `research/tooling/labtool-push-retry-behavior.md`, with the Linux-only and version 1.2 limits stated. These are your measurements; I didn't re-run them.
- **Index:** the store had no `MEMORY.md`, so I added a one-line `# Global memory` heading and let the index tool generate the rest. Its check then passed.
- **Stale or dormant entries:** none invalidated or moved to Cold storage. There is no drafts folder.

**Delivery**
- **Knowledge sync:** commit `1a7f038` pushed; the repo is clean and level with its remote.
- **Chief handoff:** `inbox/wrapup-firstmate.md` committed and pushed (`67875dc`, exit 0). It records the missing budget setting and ends `Waiting on you: nothing`.

**Open work**
- There were no unfinished threads, so no issues were needed or filed.
- There is no parked file, and no backlog records were filed or changed.
- There are no secondmates (the check reported 0, with no exceptions).
