#!/bin/bash
# SessionStart: remind about Cairn vault write-back when the session starts in a work-classified repo
d=$(jq -r '.cwd // empty' 2>/dev/null)
case "$d" in
  */.repos/github.com/joshua-project/*|*/.repos/github.com/jbctechsolutions/jp-*|*/.repos/github.com/jbctechsolutions/joshua*)
    : # JP write-back to Cairn is paused (see apps/agents/AGENTS.md)
    ;;
  */.repos/github.com/jbctechsolutions/*)
    repo=$(basename "$d")
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"📝 Cairn write-back: this session is in %s — if it produces a decision, status change, or new fact, add a dated line under ## Log in its ~/vaults/cairn/20-projects/ note (see the repo CLAUDE.md for which one) and commit before you finish."}}\n' "$repo"
    ;;
  *)
    : # non-work repo — no reminder
    ;;
esac
exit 0
