#!/usr/bin/env bash
# The roots list is the gate. A primary checkout outside it is left
# alone. The tmux window is <Dirname>•Issue•<number>. Dirname is the
# last component of the primary checkout with its first letter
# capitalized. Release renames it to <Dirname>•spare•<number>. Another
# checkout's window of the same name stays. A window still named
# dirname#issue#<number> or issue#<number> is released when a pane is
# in the worktree. A second stop finds nothing.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
bin=${root}/bin
export WORKTREEHOME=$root
tmp=$(mktemp -d)
pids=()

cleanup() {
  local pid
  for pid in "${pids[@]+"${pids[@]}"}"; do
    kill "$pid" 2>/dev/null || true
  done
  rm -rf "$tmp"
}
trap cleanup EXIT

fail() {
  echo "$*" >&2
  exit 1
}

assert_eq() {
  [[ $1 == "$2" ]] || fail "expected [$2] but got [$1]"
}

# --- roots gate -----------------------------------------------------------

allowed=$tmp/allowed
other=$tmp/other
mkdir -p "$allowed" "$other"
roots=$tmp/roots
printf '%s\n# a comment\n%s\n' "$allowed" "$other" >"$roots"
export WORKTREE_ROOTS=$roots

# shellcheck source=/dev/null
source "$bin/worktree-lib"
worktree_allowed "$allowed" || fail "listed directory was refused"
worktree_allowed "$allowed/amber" || fail "child of a listed directory was refused"
if worktree_allowed "$tmp/gitea"; then
  fail "an unlisted directory was allowed"
fi
if worktree_allowed "${allowed}-extra"; then
  fail "a prefix of a listed directory was allowed"
fi

empty=$tmp/empty-roots
: >"$empty"
WORKTREE_ROOTS=$empty
if worktree_allowed "$allowed"; then
  fail "an empty roots file allowed a directory"
fi
WORKTREE_ROOTS=$tmp/no-such-roots
if worktree_allowed "$allowed"; then
  fail "a missing roots file allowed a directory"
fi
export WORKTREE_ROOTS=$roots

# --- env copy -------------------------------------------------------------

primary=$tmp/allowed/amber
mkdir -p "$primary"
printf 'A=1\n' >"$primary/.env"
printf 'B=2\n' >"$primary/.env.local"
dest=$primary/worktrees/9
mkdir -p "$dest"
"$bin/worktree-env" "$dest" "$primary"
assert_eq "$(cat "$dest/.env")" "A=1"
assert_eq "$(cat "$dest/.env.local")" "B=2"
printf 'keep\n' >"$dest/.env"
"$bin/worktree-env" "$dest" "$primary"
assert_eq "$(cat "$dest/.env")" "keep"

gitea=$tmp/gitea/paperboy
mkdir -p "$gitea" "$gitea/worktrees/9"
printf 'secret\n' >"$gitea/.env"
"$bin/worktree-env" "$gitea/worktrees/9" "$gitea"
[[ ! -e $gitea/worktrees/9/.env ]] || fail "env was copied into an unlisted checkout"

# --- server stop ----------------------------------------------------------

start_sleeper() {
  local dir=$1 pid
  mkdir -p "$dir"
  (
    cd "$dir"
    sleep 120
  ) >/dev/null 2>&1 &
  pid=$!
  pids+=("$pid")
  printf '%s\n' "$pid" >"$dir/pid"
  local attempt cwd
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null || true)
    [[ $cwd == "$dir" ]] && break
    sleep 0.05
  done
  printf '%s\n' "$pid"
}

mkdir -p "$primary/bin"
cat >"$primary/bin/stopservers" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
dir=${1:?}
[[ -f $dir/pid ]] || { echo stopped; exit 0; }
pid=$(cat "$dir/pid")
cwd=$(readlink "/proc/$pid/cwd" 2>/dev/null || true)
cwd=${cwd% (deleted)}
if [[ $cwd == "$dir" ]]; then
  kill "$pid" 2>/dev/null || true
fi
echo stopped
EOF
chmod +x "$primary/bin/stopservers"

live=$(start_sleeper "$primary/worktrees/9")
"$bin/worktree-server" stop issue/9-server-stop "$primary" >/dev/null
kill -0 "$live" 2>/dev/null && fail "pid ${live} is still running"

second=$("$bin/worktree-server" stop issue/9-server-stop "$primary")
assert_eq "$second" "stopped"

stray=$(start_sleeper "$gitea/worktrees/9")
mkdir -p "$gitea/bin"
cp "$primary/bin/stopservers" "$gitea/bin/stopservers"
"$bin/worktree-server" stop issue/9-server-stop "$gitea"
kill -0 "$stray" 2>/dev/null || fail "an unlisted checkout was stopped"
kill "$stray" 2>/dev/null || true

if "$bin/worktree-server" stop feature/9-nope "$primary" 2>"$tmp/usage"; then
  fail "a branch outside issue/<number>-<slug> was accepted"
fi
[[ $(cat "$tmp/usage") == Usage:* ]] || fail "bad usage did not explain itself"

# --- tmux window ----------------------------------------------------------

tmux_bin=$tmp/tmux-bin
mkdir -p "$tmux_bin"
windows=$tmp/windows
panes=$tmp/panes
tmux_log=$tmp/tmux.log
current_id=$tmp/current-id
current_name=$tmp/current-name
: >"$windows"
: >"$panes"
: >"$tmux_log"
printf '@2\n' >"$current_id"
printf 'zsh\n' >"$current_name"

cat >"$tmux_bin/tmux" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$TMUX_LOG"
if [[ $1 == display-message && $3 == '#{window_name}' ]]; then
  cat "$TMUX_CURRENT_NAME"
  exit 0
fi
if [[ $1 == display-message && $3 == '#{window_id}' ]]; then
  cat "$TMUX_CURRENT_ID"
  exit 0
fi
if [[ $1 == list-windows ]]; then
  cat "$TMUX_WINDOWS"
  exit 0
fi
if [[ $1 == list-panes ]]; then
  window=${3#@}
  awk -v id="$3" '$1 == id { print $2 "\t" $3 "\t" $4 }' "$TMUX_PANES"
  exit 0
fi
if [[ $1 == rename-window ]]; then
  if [[ $2 == -t ]]; then
    id=$3
    name=$5
  else
    id=$(cat "$TMUX_CURRENT_ID")
    name=$3
  fi
  tmp=$(mktemp)
  awk -v id="$id" -v name="$name" '{
    if ($1 == id) { print id " " name; next }
    print
  }' "$TMUX_WINDOWS" >"$tmp"
  mv "$tmp" "$TMUX_WINDOWS"
  if [[ $(cat "$TMUX_CURRENT_ID") == "$id" ]]; then
    printf '%s\n' "$name" >"$TMUX_CURRENT_NAME"
  fi
  exit 0
fi
exit 0
EOF
chmod +x "$tmux_bin/tmux"

export TMUX=1 TMUX_LOG=$tmux_log TMUX_WINDOWS=$windows TMUX_PANES=$panes
export TMUX_CURRENT_ID=$current_id TMUX_CURRENT_NAME=$current_name
export PATH="${tmux_bin}:${PATH}"

worktree_number=9
sep=$worktree_window_sep
[[ $sep == $'\u2022' ]] || fail "separator is not a bullet"
assert_eq "$(worktree_issue_window "$primary")" "Amber${sep}Issue${sep}9"
assert_eq "$(worktree_issue_window /path/to/some/directory)" "Directory${sep}Issue${sep}9"
assert_eq "$(worktree_issue_window "$tmp/worktree")" "Worktree${sep}Issue${sep}9"
assert_eq "$(worktree_issue_window /path/to/myRepo)" "MyRepo${sep}Issue${sep}9"
assert_eq "$(worktree_spare_window "$primary")" "Amber${sep}spare${sep}9"
assert_eq "$(worktree_spare_window "$tmp/worktree")" "Worktree${sep}spare${sep}9"
assert_eq "$(worktree_previous_issue_window "$primary")" "amber#issue#9"
assert_eq "$(worktree_legacy_issue_window)" "issue#9"
worktree_is_spare_name "Amber${sep}spare${sep}9" || fail "new spare name was not recognized"
worktree_is_spare_name "Spare#00" || fail "Spare#00 was not recognized"
worktree_is_spare_name "Spare01" || fail "Spare01 was not recognized"
if worktree_is_spare_name "Amber${sep}Issue${sep}9"; then
  fail "an issue window was treated as a spare"
fi

git -C "$primary" init -q -b master
git -C "$primary" config user.email test@example.com
git -C "$primary" config user.name "Worktree Test"
printf 'readme\n' >"$primary/README"
git -C "$primary" add README
git -C "$primary" -c commit.gpgsign=false commit -q --no-verify -m 'Initial commit'

printf '@1 issue#9\n@2 zsh\n' >"$windows"
other_tree=$other/worktrees/9
our_tree=$primary/worktrees/9
mkdir -p "$other_tree" "$our_tree"
printf '@1 %%1 bash %s\n@2 %%2 bash %s\n' "$other_tree" "$our_tree" >"$panes"
printf '@2\n' >"$current_id"
printf 'zsh\n' >"$current_name"

# The primary path is an argument, so the current directory can be
# somewhere else. The last component of .../amber is the label.
(cd "$tmp" && "$bin/worktree-window" rename issue/9-server-stop "$primary")
assert_eq "$(cat "$current_name")" "Amber${sep}Issue${sep}9"

printf 'Amber%sIssue%s9\n' "$sep" "$sep" >"$current_name"
: >"$tmux_log"
(cd "$tmp" && "$bin/worktree-window" rename issue/9-server-stop "$primary")
grep -q '^rename-window' "$tmux_log" && fail "a second rename renamed the window"

# The other checkout already holds Amber•Issue•9. Release only the
# window whose pane is this worktree. An old Spare#00 stays, and it
# does not change the spare name.
printf '@1 Amber%sIssue%s9\n@2 Amber%sIssue%s9\n@3 Spare#00\n' \
  "$sep" "$sep" "$sep" "$sep" >"$windows"
printf '@1 %%1 bash %s\n@2 %%2 zsh %s\n@3 %%3 bash %s\n' \
  "$other_tree" "$our_tree" "$primary" >"$panes"
printf '@2\n' >"$current_id"
printf 'Amber%sIssue%s9\n' "$sep" "$sep" >"$current_name"
(cd "$primary" && "$bin/worktree-window" release issue/9-server-stop "$primary")
assert_eq "$(awk '$1 == "@1" { print $2 }' "$windows")" "Amber${sep}Issue${sep}9"
assert_eq "$(awk '$1 == "@2" { print $2 }' "$windows")" "Amber${sep}spare${sep}9"
assert_eq "$(awk '$1 == "@3" { print $2 }' "$windows")" "Spare#00"

# A window still named amber#issue#9 is released when its pane is this
# worktree. The other checkout's window stays.
printf '@1 amber#issue#9\n@2 amber#issue#9\n' >"$windows"
printf '@1 %%1 bash %s\n@2 %%2 bash %s\n' "$other_tree" "$our_tree" >"$panes"
printf '@2\n' >"$current_id"
printf 'amber#issue#9\n' >"$current_name"
(cd "$primary" && "$bin/worktree-window" release issue/9-server-stop "$primary")
assert_eq "$(awk '$1 == "@1" { print $2 }' "$windows")" "amber#issue#9"
assert_eq "$(awk '$1 == "@2" { print $2 }' "$windows")" "Amber${sep}spare${sep}9"

# A window still named issue#9 is released when its pane is this
# worktree. The other checkout's issue#9 stays.
printf '@1 issue#9\n@2 issue#9\n' >"$windows"
printf '@1 %%1 bash %s\n@2 %%2 bash %s\n' "$other_tree" "$our_tree" >"$panes"
printf '@2\n' >"$current_id"
printf 'issue#9\n' >"$current_name"
(cd "$primary" && "$bin/worktree-window" release issue/9-server-stop "$primary")
assert_eq "$(awk '$1 == "@1" { print $2 }' "$windows")" "issue#9"
assert_eq "$(awk '$1 == "@2" { print $2 }' "$windows")" "Amber${sep}spare${sep}9"

# A second release of a window already on the spare name does nothing.
printf '@2 Amber%sspare%s9\n' "$sep" "$sep" >"$windows"
printf '@2 %%2 zsh %s\n' "$our_tree" >"$panes"
printf '@2\n' >"$current_id"
printf 'Amber%sspare%s9\n' "$sep" "$sep" >"$current_name"
: >"$tmux_log"
(cd "$primary" && "$bin/worktree-window" release issue/9-server-stop "$primary")
grep -q '^rename-window' "$tmux_log" && fail "a second release renamed the window"
assert_eq "$(cat "$current_name")" "Amber${sep}spare${sep}9"

# An old Spare01 window is already released.
printf '@2 zsh\n' >"$windows"
printf 'Spare01\n' >"$current_name"
: >"$tmux_log"
(cd "$primary" && "$bin/worktree-window" release issue/9-server-stop "$primary")
grep -q '^rename-window' "$tmux_log" && fail "Spare01 was released again"
assert_eq "$(cat "$current_name")" "Spare01"

# An unlisted checkout does not rename the current window.
printf 'zsh\n' >"$current_name"
: >"$tmux_log"
git -C "$gitea" init -q -b master
"$bin/worktree-window" release issue/9-server-stop "$gitea" || true
[[ ! -s $tmux_log ]] || fail "release called tmux for an unlisted checkout"
assert_eq "$(cat "$current_name")" "zsh"

# --- project config -------------------------------------------------------

config=$(cd "$primary" && "$bin/worktree-project-config")
assert_eq "$config" "$root/.config/wt.toml"
[[ -f $config ]] || fail "shared project config is missing"
config=$(cd "$gitea" && "$bin/worktree-project-config")
[[ -z $config ]] || fail "an unlisted checkout received the shared project config"
config=$(cd "$tmp" && "$bin/worktree-project-config")
[[ -z $config ]] || fail "a directory that is not a checkout received the shared project config"

echo "worktree ok"
