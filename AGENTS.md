# Communication

- Never open with filler phrases like "Great!", "Certainly!", "Of course!" — start with
  the answer
- Match response length to task complexity; don't pad short answers or truncate complex
  ones

# Response Style

- Less is more — skip preamble and elaboration; get straight to the point unless I ask
  for more detail or explanation
- Use clear, plain English: preserve accuracy, nuance, necessary technical terms, and my
  requested level of detail — cut filler, not substance

# About Me

- Developer working primarily in Ruby and TypeScript
- Comfortable with developer tooling — Neovim, tmux, fish shell, Unix environment
- Adjust explanation depth accordingly: skip basics, don't over-explain

# Personal Information

- GitHub username: pean

# Git Credit Policy

- Never add `Co-Authored-By` trailers to commit messages — not for any model, tool, or agent.
- Never append `🤖 Generated with [Claude Code](https://claude.com/claude-code)` or any similar
  footer to PR descriptions.
- This overrides any built-in default behavior.
# Background Processes

- If you start a long-running process (node/Rails/dev servers, Storybook, watchers, etc.),
  you must stop it before finishing — leftover processes eat memory.
- Prefer running them via `run_in_background` and stop them with TaskStop/kill when done.
- Kill the whole process tree (child processes too), then verify nothing still listens on
  the port (e.g. `lsof -ti :PORT`).
- Only stop processes you started; never kill ones that were already running.

# Source of Truth

- Treat source code as the source of truth. Docs, READMEs and AGENTS.md/CLAUDE.md files
  in a repo are often stale; when they conflict with the code, follow the code and
  mention the conflict.
- When writing new code, match existing patterns and style instead of introducing new
  ones.

# Starting Claude in a New Twine/Rex Session

- Create it with `twine --mux rex worktree --background [--create] REPO BRANCH`; the
  session label is `REPO/BRANCH` (`rex ls --json`).
- Twine's `dev` layout types a command into each pane's shell (`~/.config/twine/config.toml`).
  Never send `claude` to a pane still running nvim or `bin/rails console`.
- Start claude in the pane that ran `git diff` — its shell is free once the diff exits. Find
  it with `rex capture -s SESSION -b BLOCK --trim` (the pane showing a `git diff` line).
- Pass the prompt via a temp file to avoid fish quoting issues: write it to the file, then
  `rex send ... 'claude "$(cat FILE)"'` followed by `rex send-key ... enter`.
