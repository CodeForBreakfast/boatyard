# Registering the top bead

Stop if your own `BEADS_ACTOR` is missing. In Claude Code set `session=${CLAUDE_CODE_SESSION_ID:?}`. In Codex check that sign-on registered your thread in your berth before claiming. Set `session` in the same shell as the claim commands on either runtime. Stop and report a missing or mismatched binding.

```bash
set -eo pipefail
session=${CODEX_THREAD_ID:?}
berth list | jq -e --arg id "${BERTH_ID:?}" --arg session "$session" \
  '[.[] | select(.id == $id) | .agent_session] == [$session]' >/dev/null
```
