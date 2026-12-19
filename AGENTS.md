# Worktree practice

Apply this file only when the primary checkout is under a directory
listed in `roots` in this checkout. `~/.config/worktree/roots`
overrides that file when it exists. A missing file allows nothing.
Do not define a shell function named `wt`.

The scripts in this checkout are the commands. The project config is
`.config/wt.toml` in this checkout. A repository does not keep a copy
of either. The interactive `wt` function in
`~/git/dotfiles/bash/my_programs` sets `WORKTRUNK_PROJECT_CONFIG_PATH`
to that file for one command when the primary checkout is on the roots
list, and leaves the variable unset everywhere else. The `wt` binary
does not set it. A non-interactive shell runs the binary, so export
the variable before `wt` or the hooks do not run. `WORKTREEHOME` names
this checkout. Login adds `bin` to `PATH`.

[Worktrunk](https://worktrunk.dev/) (`wt`) is the git worktree
interface. `gh` is the GitHub interface.

## Branch and directory

Create the GitHub issue first. Every change has one. `gh issue create`
prints the issue URL. The `<number>` is the last segment of that URL.
It is the number in the branch and the directory. The tmux window is
`<Dirname>•Issue•<number>`.

The branch is `issue/<number>-<lowercase-slug>`. The slug is lowercase
letters and digits, split by single hyphens. The directory is
`worktrees/<number>` under the primary checkout. `/worktrees/` is
gitignored. Pass the directory, because Worktrunk's default path is a
sibling of the checkout:

```bash
export WORKTRUNK_PROJECT_CONFIG_PATH="${WORKTREEHOME:-$HOME/git/worktree}/.config/wt.toml"
url=$(gh issue create --title "Short imperative title")
number=${url##*/}
wt switch --create "issue/${number}-short-title" \
  --path "worktrees/${number}" --yes
```

`--yes` runs the pre-start copy when this machine has not yet approved
that command. After `wt config approvals add --yes`, a later create
can omit `--yes`. The variable stays required in a non-interactive
shell.

A later `wt switch issue/123-short-title` returns to that directory.
`wt list` shows the worktrees. `wt switch pr:123` checks out a GitHub
pull request. The primary checkout stays on the default branch.

A new issue, bug, or other change is done in its own worktree. At the
start of a coding session, run `wt list` and confirm the current
worktree and branch. Work only in that worktree. Do not switch another
session's worktree. Several sessions are safe when each has its own
worktree. Leave the primary checkout untouched until that worktree
exists.

`git mv` is how a tracked file moves.

## Issues and pull requests

Worktrunk does not create GitHub issues and does not manage a board.
Issues live in the GitHub repository that owns the change. One GitHub
Project at the account or organization level is the board. Its status
field is Backlog, In Progress, and Done. Moving a card is a GitHub
Project action, separate from the commands in this file. `Closes #123`
in the pull request body links the work to the issue.

Open the pull request when the task asks for it:

```bash
gh pr create
```

The pull request body contains `Closes #123`.

## Commits

Propose the commit message. Commit when the task asks for a commit.

- Subject is imperative, at most 72 characters, with no trailing period.
- A blank line follows the subject.
- Body lines are at most 80 characters.
- Do not indent the message.
- The issue link belongs in the pull request body as `Closes #123`.

## Tmux

The tmux server is shared by every checkout. The window name is
`<Dirname>•Issue•<number>`. `<Dirname>` is the last component of the
primary checkout path with its first letter capitalized, so
`~/path/to/some/directory` is `Directory` and this checkout is
`Worktree`. The worktree directory stays `worktrees/<number>`. Rename
turns allow-rename off, so the shell title does not replace the name.
A second rename sets the same name. A branch that is not
`issue/<number>-<slug>` does not rename the window.

`wt remove` renames a window of that name to
`<Dirname>•spare•<number>`. The number is the issue number. A window
still named `<dirname>#issue#<number>` or `issue#<number>` is released
the same way. A window already named `<Dirname>•spare•<number>`,
`Spare#nn`, or `Sparenn` stays. Another checkout's window of the same
name stays. Shells in the released window are sent to the repository
root. Outside tmux the window command does nothing. A second release
finds nothing to rename.

## Env and the dev server

The pre-start hook copies `.env` and `.env.local` from the primary
checkout when the worktree does not already have them. It runs only
when `WORKTRUNK_PROJECT_CONFIG_PATH` names this config. An existing
file stays. A missing source is skipped. A second create leaves the
copy in place.

A checkout that runs a dev stack provides `bin/stopservers`. The
stop command receives the worktree directory, including after that
directory has been deleted. A checkout without that command has
nothing to stop. A second stop finds nothing and exits 0.

## Privileged system actions

Use the Omarchy command-line program that prompts for sudo for privileged
system actions. In Daryn, use `bin/postgresql` for PostgreSQL service
actions; do not invoke `pkexec` or `systemctl` directly.

## Cleanup

When a pull request is merged, or when told `PR merged`, clean up in
that same turn. From the primary checkout, update the default branch,
stop that worktree's dev server, remove the worktree, then delete the
remote branch if it is still there:

```bash
export WORKTRUNK_PROJECT_CONFIG_PATH="${WORKTREEHOME:-$HOME/git/worktree}/.config/wt.toml"
cd /path/to/primary
default=$(git symbolic-ref --short refs/remotes/origin/HEAD)
default=${default#origin/}
git switch "$default"
git pull --ff-only
worktree-server stop issue/123-short-title
wt remove issue/123-short-title
remote=issue/123-short-title
if git ls-remote --exit-code --heads origin "$remote" >/dev/null; then
  git push origin --delete "$remote"
fi
```

Removal waits until the worktree is clean. GitHub deletes the head
branch on merge. The remote delete runs only when the branch is still
there. A second cleanup finds it gone and skips the push. A pull
request closed with its branch still unmerged loses the worktree and
keeps the branch.

## Principles

These 24 principles steer judgment calls. They never replace a rule in this
file or an accepted decision.

- **Build less:** Laziness Protocol, Subtract Before You Add, Minimize Reader Load,
  Redesign from First Principles, Outcome-Oriented Execution.
- **Think first:** Foundational Thinking, Attack the Premise, Experience First,
  Exhaust the Design Space, Build the Lever.
- **Architecture:** Model the Domain, Boundary Discipline, Type System Discipline,
  Make Operations Idempotent, Migrate Callers Then Delete Legacy APIs,
  Separate Before Serializing Shared State.
- **Verification:** Prove It Works, Fix Root Causes, Sequence Work into Verifiable
  Units, Test Behavior Not Implementation, Explain the Number.
- **Delegation and meta:** Guard the Context Window, Never Block on the Human,
  Encode Lessons in Structure.

Rules:

- **Cite the principle you applied.** A pull request's implementation notes,
  and any non-obvious decision in an issue or pull request comment, names
  the principle and the decision it changed:
  `Principle: <name> - <decision>`. A name with no decision does not count.
- **Prove It Works.** Before calling a task done, run the real thing and
  show the real result: the page exercised, the command output, the rows
  written, the CI log. A green test run is a proxy. Put the evidence where
  the task asks for it.
- **Never Block on the Human applies only to reversible local work** (code,
  notes, drafts, branches). It does not cover the approval list in this
  file.
- **Make Operations Idempotent.** A script or CI step that changes state
  says what a second run does, and what a run after a crash does.
- **Encode Lessons in Structure.** When a correction is made twice, add a
  test or a CI check in `test/worktree_test.sh`. Do not add another
  paragraph here for the same correction.
- A new accepted choice is a rule in this file. Do not overturn an
  accepted decision in code without changing that rule.

## This repository

The check is `bin/test`. The roots file is the whitelist.
