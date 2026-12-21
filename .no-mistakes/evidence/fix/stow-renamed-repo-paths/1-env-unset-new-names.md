# Real Claude Code /stow session: 1-env-unset-new-names

## Disposable repos after the session (remote commits)
```
git_chief.git
  dfcbf0a chore(inbox): wrapup firstmate
  a139b35 seed
      inbox/wrapup-firstmate.md
git_skills.git
  9c5aca3 docs(memory): record labtool failed-push exit status and retry timing
  e1075f1 seed
      global-memory/MEMORY.md
      global-memory/labtool-sync-exit-zero-on-failed-push.md
      research/tooling/labtool-failed-push-retry-behavior.md
```

## Receipt printed by /stow

Captain, both items are saved and pushed, but **I can't call this session safe to reset**: the memory size limit isn't set in this home.

**Saved**
- **Tool gotcha** (`labtool --sync` exits 0 on a failed push): `/home/prekabreki/git/skills/global-memory/labtool-sync-exit-zero-on-failed-push.md`
- **Research note** (3 retries at 5 s, timed at 15 s, Linux only): `/home/prekabreki/git/skills/research/tooling/labtool-failed-push-retry-behavior.md`
- **Index:** the store had no `MEMORY.md`, so I created it empty and let the tool generate it. Its index check passed. The doctor report says the pre-commit hook isn't set up in that copy, and I left it that way.
- **Sync:** pushed as `9c5aca3` to `/tmp/lab/remotes/git_skills.git`; nothing is left unpushed.
- **Handoff:** `/home/prekabreki/git/chief/inbox/wrapup-firstmate.md` was committed and pushed (exit 0). It ends `Waiting on you: nothing`.

**Destinations checked**

| Destination | Candidates, in order | Used |
|---|---|---|
| Skills store | `$SKILLS_HOME` (unset), `/home/prekabreki/git/skills` (exists), `C:/git/skills` (absent) | `/home/prekabreki/git/skills` |
| Global memory | `global-memory` under the same candidates | `/home/prekabreki/git/skills/global-memory` |
| Research | `research` under the same candidates | `/home/prekabreki/git/skills/research` |
| Handoff | `$CHIEF_HOME` (unset), `/home/prekabreki/git/chief` (exists), `C:/git/chief` (absent) | `/home/prekabreki/git/chief` |

**Startup memory** (`/tmp/lab/home/data`)
- **Limit:** the check failed before and after with `invalid config/startup-memory-budget - file is absent`. I didn't assume a default or remove anything.
- **Size:** by my own count using the tool's bytes ÷ 3 estimate, about 199 tokens before and 214 after.
- **`captain.md`:** rewritten, only to add the one-line pointer to the memory tier rules.
- **`captain-shared.md` and `learnings.md`:** unchanged; neither exists.

**Everything else**
- There are no secondmates.
- There are no unfinished threads, so no issues were needed or filed.
- There is no parked file.
- I filed or changed no backlog records and opened no decisions for you.
- No stored entries needed correcting or retiring, and no drafts are waiting.

**Before a reset:** set this home's memory limit in `/tmp/lab/home/config/startup-memory-budget` and rerun the stow. Nothing you listed is waiting to be captured.
