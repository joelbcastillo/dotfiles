# Worktrunk (wt) — one git worktree per agent (replaced dmux).
# Shell integration lets `wt switch` change this shell's directory.
if command -v wt >/dev/null 2>&1; then
  eval "$(wt config shell init zsh)"
fi

# wtn <branch> — new worktree branched from a FRESH origin/<default>.
# Bare `wt switch -c` branches from the LOCAL default branch, which on a
# many-agent machine is usually behind origin — the cause of the recurring
# Alembic revision collisions. Resolving the default from origin/HEAD keeps
# dev-default repos (jp-adopt-platform, the mcp-office365 fork) correct.
wtn() {
  [[ -n "$1" ]] || { echo "usage: wtn <branch>" >&2; return 1; }
  git fetch origin || return 1
  # Refresh origin/HEAD: fetch alone won't move it if the remote's default
  # branch changed after clone. Best-effort; the fallback below still covers it.
  git remote set-head origin --auto >/dev/null 2>&1
  local base
  base="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)" ||
    base="origin/$(git remote show origin | sed -n 's/.*HEAD branch: //p')"
  [[ "$base" != "origin/" ]] || { echo "wtn: cannot resolve origin's default branch" >&2; return 1; }
  wt switch --create "$1" --base "$base"
}
