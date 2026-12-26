#!/bin/zsh
# Self-check for the multi-account `op` wrapper and SSH-only token loading.
# Uses a stub `op` and fake tokens; never talks to 1Password.
set -e
REPO_ROOT="${0:A:h:h}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/home/.config/op"
print -r -- '#!/bin/sh
echo "${OP_SERVICE_ACCOUNT_TOKEN:-none}|$*"' > "$T/bin/op"
chmod +x "$T/bin/op"
print 'export OP_SERVICE_ACCOUNT_TOKEN=WORK'   > "$T/home/.config/op/token-work.sh"
print 'export OP_SERVICE_ACCOUNT_TOKEN=CLIENT' > "$T/home/.config/op/token-client.sh"
ln -s token-work.sh "$T/home/.config/op/ssh-token.sh"

check() {
  if [[ "$2" == "$3" ]]; then echo "✅ PASS: $1"
  else echo "❌ FAIL: $1"; echo "  expected: $2"; echo "  actual:   $3"; exit 1; fi
}

export HOME="$T/home"
path=("$T/bin" $path)
source "$REPO_ROOT/shells/zsh/zsh.before/1password.zsh"

unset OP_SERVICE_ACCOUNT_TOKEN
check "no token: args pass through" "none|read --account client.1password.com op://a/b/c" "$(op read --account client.1password.com op://a/b/c)"

export OP_SERVICE_ACCOUNT_TOKEN=WORK
check "bare op uses default token"  "WORK|vault list" "$(op vault list)"
check "--account before subcommand" "CLIENT|vault list" "$(op --account client vault list)"
check "-a before subcommand"        "CLIENT|vault list" "$(op -a client vault list)"
check "--account after subcommand"  "CLIENT|read op://a/b/c" "$(op read --account client.1password.com op://a/b/c)"
check "--account=NAME"              "CLIENT|read op://a/b/c" "$(op read --account=client op://a/b/c)"
check "args after -- untouched"     "CLIENT|run -- cmd --account x" "$(op run --account client -- cmd --account x)"
check "missing token file fails"    "refused" "$(op read --account nope op://a/b/c 2>/dev/null || echo refused)"
check "parent token unchanged"      "WORK" "$OP_SERVICE_ACCOUNT_TOKEN"

unset OP_SERVICE_ACCOUNT_TOKEN
# GITHUB_PERSONAL_ACCESS_TOKEN set so zshenv skips its 1Password lookup.
load() { env -u SSH_CONNECTION HOME="$HOME" GITHUB_PERSONAL_ACCESS_TOKEN=x "$@" zsh -fc "source '$REPO_ROOT/shells/zsh/zshenv'; print -r -- \${OP_SERVICE_ACCOUNT_TOKEN:-none}"; }
check "local shell: no token"  "none" "$(load)"
check "SSH shell: token loaded" "WORK" "$(load SSH_CONNECTION=1)"
op-remote on
check "op-remote on: this shell"     "WORK" "${OP_SERVICE_ACCOUNT_TOKEN:-none}"
unset OP_SERVICE_ACCOUNT_TOKEN
check "op-remote on: new local shell" "WORK" "$(load)"
op-remote on
op-remote off
check "op-remote off: this shell"     "none" "${OP_SERVICE_ACCOUNT_TOKEN:-none}"
check "op-remote off: new local shell" "none" "$(load)"
rm "$HOME/.config/op/ssh-token.sh"
check "op-remote on without a token fails" "refused" "$(op-remote on 2>/dev/null || echo refused)"
