---
name: continue-roadmap
description: Take the next available goal off the pinned roadmap issue and drive it through `/work`.
disable-model-invocation: true
---

Pick the next goal on the roadmap and hand it to `/work`. Talk to the user in their language.

1. **Find the roadmap.** `gh issue list --label roadmap --state open --json number,title`. None: say so and stop.
2. **Tick what shipped.** Read its body (`gh issue view <n> --json body -q .body`). Every unticked line with a spec linked whose PR is merged (`gh pr list --state merged --search '"Part of #<spec>" in:body'` finds one) is ticked, as _Shipped_ in `docs/agents/issue-tracker.md` says, in one edit of the roadmap. Done when no unticked line links a spec with a merged PR.
3. **Pick the goal.** From that body, take the **next goal** as _Roadmap_ in `docs/agents/issue-tracker.md` defines it. Every unticked line is linked or waits on a `needs`: list the ones waiting and what each needs, suggest `/wayfinder` for the first, and stop.
4. **Hand it to `/work`.** Say which goal and phase you took. When a session-title tool is available (in the Claude desktop app, `mcp__ccd_session_mgmt__set_session_title` with `session_id: "self"`; load it with ToolSearch if it is deferred), rename this session to the goal, shortened to a few words (e.g. "Bun spike"), so it doesn't stay titled `/continue-roadmap`. `/work` cannot be invoked as a skill (`disable-model-invocation`), so read `.claude/skills/work/SKILL.md` and follow it from its step 1 with the goal's line, minus the checkbox, as `$ARGUMENTS`.
