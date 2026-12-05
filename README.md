# worktree

Shared Worktrunk helpers for checkouts under the roots list.

The roots file is `roots` in this checkout. One absolute directory
per line. `~/.config/worktree/roots` overrides it when that file
exists. A checkout is included when its primary directory is a listed
path or a directory under it. A missing or empty file includes
nothing.

Login sets `WORKTREEHOME` from `~/git/dotfiles/bash/home-dirs` and
adds `bin` to `PATH` from `my_paths`.

```bash
export WORKTRUNK_PROJECT_CONFIG_PATH="${WORKTREEHOME:-$HOME/git/worktree}/.config/wt.toml"
wt switch --create issue/123-short-title --path worktrees/123 --yes
```

The branch is `issue/<number>-<lowercase-slug>`. The directory is
`worktrees/<number>`. The tmux window is `<Dirname>•Issue•<number>`
on every checkout. `<Dirname>` is the last component of the primary
checkout path with its first letter capitalized. Release renames that
window, and a window still named `<dirname>#issue#<number>` or
`issue#<number>`, to `<Dirname>•spare•<number>` and leaves another
checkout's window of the same name in place.

The hooks live in `.config/wt.toml` in this checkout. The interactive
`wt` function points `WORKTRUNK_PROJECT_CONFIG_PATH` at that file for
a roots checkout and leaves the variable unset everywhere else. The
`wt` binary does not set it. A non-interactive shell exports it, or
the pre-start copy of `.env` and `.env.local` does not run. A
repository does not keep its own copy. A dev stack provides
`bin/stopservers`. The stop command receives the worktree path. A
second run finds nothing.

```bash
bin/test
```
