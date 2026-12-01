# worktree

Shared Worktrunk helpers for checkouts under the roots list.

The roots file is `roots` in this checkout. One absolute directory
per line. `~/.config/worktree/roots` overrides it when that file
exists. A checkout is included when its primary directory is a listed
path or a directory under it. A missing or empty file includes
nothing. `~/gitea` is not listed. Those repositories use `sdlc`.

Login sets `WORKTREEHOME` from `~/git/dotfiles/bash/home-dirs` and
adds `bin` to `PATH` from `my_paths`.

```bash
wt switch --create issue/123-short-title --path worktrees/123
```

The branch is `issue/<number>-<lowercase-slug>`. The directory is
`worktrees/<number>`. The tmux window is `issue#123` on every checkout.
Release renames that window to the next free `Spare#nn` and leaves
another checkout's window of the same name in place.

A repository that wants the hooks keeps `bin/worktree-env`,
`bin/worktree-window`, and `bin/worktree-server` as wrappers, plus
`.config/wt.toml`. A dev stack adds `bin/worktree-stop`. The stop
command receives the worktree path. A second run finds nothing.

```bash
bin/test
```
