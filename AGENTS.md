# Worktree practice

Use the `worktree-workflow` skill for the shared issue and Worktrunk workflow.
Apply that workflow only when the primary checkout is under a directory listed
in `roots` in this checkout. `~/.config/worktree/roots` overrides
`.config/roots` when it exists. A missing roots file allows nothing.

The scripts in this checkout are the commands. The project config is
`.config/wt.toml`; repositories do not keep copies of either. The interactive
`wt` function in `~/git/dotfiles/bash/my_programs` sets
`WORKTRUNK_PROJECT_CONFIG_PATH` to this config for one command when the primary
checkout is on the roots list. The `wt` binary does not set it, so a
non-interactive shell must export it before `wt`. `WORKTREEHOME` names this
checkout. Login adds `bin` to `PATH`. Do not define a shell function named
`wt`.

The check for this repository is `bin/test`. The roots file is the whitelist.
