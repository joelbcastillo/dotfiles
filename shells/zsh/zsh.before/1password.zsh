# 1Password SSH Agent Configuration
export SSH_AUTH_SOCK=~/Library/Group\ Containers/2BUA8C4S2C.com.1password/t/agent.sock

# ── Multi-account `op` wrapper ──────────────────────────────────────────────
#
# Service-account mode binds OP_SERVICE_ACCOUNT_TOKEN to exactly one business
# account, so on a headless box each account gets its own token file at
# ~/.config/op/token-${account}.sh. Bare `op …` reads OP_SERVICE_ACCOUNT_TOKEN
# from the environment as usual (default token sourced in zshenv, from
# ~/.config/op/token.sh on a headless box or ~/.config/op/ssh-token.sh in SSH
# sessions on a laptop); `op --account NAME …` or `op read --account NAME …`
# swaps the token in a subshell so the parent shell never holds a non-default
# token.
#
# NAME can be either:
#   - the accounts.json key      (e.g. work, client-a)
#   - the 1P domain shorthand    (e.g. work.1password.com) — the
#     wrapper strips ".1password.com" and looks for the matching token file
#
# In biometric mode (no SA token), this wrapper is a no-op: `op --account` is
# already supported natively by the CLI.
op() {
  emulate -L zsh

  # Only intervene in service-account mode. Otherwise let the real op binary
  # handle everything, --account included.
  if [[ -z "${OP_SERVICE_ACCOUNT_TOKEN:-}" ]]; then
    command op "$@"
    return
  fi

  # Pull --account out of the args wherever it appears (`op read --account X …`
  # as well as `op --account X …`). Everything after `--` belongs to the
  # command `op run` launches, so stop there.
  local acct="" chosen=0
  local -a args
  if [[ "$1" == "-a" ]]; then
    acct="${2:-}"; chosen=1
    shift $(( $# > 1 ? 2 : 1 ))
  fi
  while (( $# )); do
    case "$1" in
      --)          args+=("$@"); break ;;
      --account)   acct="${2:-}"; chosen=1; shift $(( $# > 1 ? 2 : 1 )) ;;
      --account=*) acct="${1#--account=}"; chosen=1; shift ;;
      *)           args+=("$1"); shift ;;
    esac
  done

  if (( ! chosen )); then
    command op "${args[@]}"
    return
  fi

  local key="${acct%.1password.com}"
  local tf="${HOME}/.config/op/token-${key}.sh"
  if [[ ! -f "$tf" ]]; then
    print -u2 "op: no service-account token for '$key' (looked for $tf)"
    print -u2 "op: rotate one with: bash ~/.repos/github.com/your-org/your-laptop-repo/scripts/laptop/rotate-service-account.sh <ssh-target> ${key}"
    return 1
  fi
  ( unset OP_SERVICE_ACCOUNT_TOKEN
    source "$tf"
    command op "${args[@]}" )
}

# Laptop switch for working remotely without SSH (Rex, Claude remote control).
# Applies to this shell and every new one until turned off.
op-remote() {
  local cfg="${HOME}/.config/op"
  case "${1:-}" in
    on)
      if [[ ! -f "$cfg/ssh-token.sh" ]]; then
        print -u2 "op-remote: no $cfg/ssh-token.sh on this machine"
        return 1
      fi
      touch "$cfg/remote-mode" && source "$cfg/ssh-token.sh" ;;
    off) rm -f "$cfg/remote-mode" && unset OP_SERVICE_ACCOUNT_TOKEN ;;
    "")  [[ -f "$cfg/remote-mode" ]] && print on || print off ;;
    *)   print -u2 "usage: op-remote [on|off]"; return 1 ;;
  esac
}
