# Registering the top bead

Run the block for your agent in the same shell as the claim commands. Stop and report a missing actor or session.

In Codex

```bash
set -eo pipefail
: "${BEADS_ACTOR:?}"
session=${CODEX_THREAD_ID:?}
```

In Claude Code

```bash
set -eo pipefail
: "${BEADS_ACTOR:?}"
session=${CLAUDE_CODE_SESSION_ID:?}
```
