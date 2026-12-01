# Worktree practice

Apply this file only when the primary checkout is under a directory
listed in `roots` in this checkout. `~/.config/worktree/roots`
overrides that file when it exists. A missing file allows
nothing. `~/gitea` is not on that list. There, follow that repository's
own instructions and `sdlc`. Do not source `sdlc/bin/shell-init`. Do
not define a shell function named `wt`.

The scripts in this checkout are the commands. The project config is
`.config/wt.toml` in this checkout. A repository does not keep a copy
of either. `wt` sets `WORKTRUNK_PROJECT_CONFIG_PATH` to that file when
the primary checkout is on the roots list, and leaves the variable
unset everywhere else. `WORKTREEHOME` names this checkout. Login adds
`bin` to `PATH`.

## Branch and directory

The branch is `issue/<number>-<lowercase-slug>`. The slug is lowercase
letters and digits, split by single hyphens. The directory is
`worktrees/<number>` under the primary checkout. `/worktrees/` is
gitignored. Pass the directory, because Worktrunk's default path is a
sibling of the checkout:

```bash
wt switch --create issue/123-short-title --path worktrees/123
```

A later `wt switch issue/123-short-title` returns to that directory.
`wt list` shows the worktrees. `wt switch pr:123` checks out a GitHub
pull request. The primary checkout stays on the default branch.

## Tmux

The tmux server is shared by every checkout. The window name is
`issue#<number>` everywhere. It does not include the repository name.
`wt remove` renames a window to the next free `Spare#nn`, starting at
`Spare#00`, when a pane in that window is the worktree being removed.
Another checkout's `issue#<number>` stays. Shells in the released
window are sent to the repository root. Outside tmux the window
command does nothing. A second release finds nothing to rename.

## Env and the dev server

The pre-start hook copies `.env` and `.env.local` from the primary
checkout when the worktree does not already have them. An existing
file stays. A missing source is skipped.

A checkout that runs a dev stack provides `bin/stopservers`. The
stop command receives the worktree directory, including after that
directory has been deleted. A checkout without that command has
nothing to stop. A second stop finds nothing and exits 0.

## Cleanup

When a pull request is merged, update the default branch, stop that
worktree's dev server, remove the worktree, then delete the remote
branch if it is still there:

```bash
git switch <default-branch>
git pull --ff-only
worktree-server stop issue/123-short-title
wt remove issue/123-short-title
git push origin --delete issue/123-short-title
```

Removal waits until the worktree is clean. A pull request closed with
its branch still unmerged loses the worktree and keeps the branch.

## This repository

The check is `bin/test`. The roots file is the whitelist. Do not add
`~/gitea` to it.
