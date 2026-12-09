# aineo

**A Neovim console for Claude Code: the real CLI on one side, everything you
need to steer it and review its work around it.**

[![Watch the aineo demo, 10 minutes: Claude Code in Neovim, done right](assets/demo-thumbnail.png)](https://youtu.be/IJf9Fe1E6A4)

*The demo, 10 minutes on YouTube: a feature asked for and built, servers and
their logs, shared terminals, a walkthrough, issues and their fixes, a review
of the changes, and the office with a team of agents. It is a scripted
session, in which a stand-in plays Claude's part.*

aineo is a Neovim plugin that builds a workspace around the interactive CLI of
[Claude Code](https://claude.com/claude-code). Claude Code runs in a terminal
on one side of the screen. Around it, aineo gives you a buffer to write your
next message in, a report of what Claude says it is doing, a pane of what
changed in your repository with a diff of every file, an explorer that marks
the files Claude touched, the services you run, and a tab page for each
session you run in parallel. Claude, in turn, gets tools to report to you, to
read the terminals and buffers you share with it, and to walk you through code
in your editor.

aineo is an independent project. It is not affiliated with, endorsed by or
sponsored by Anthropic; Claude Code is named here only to say what aineo works
with.

## Contents

- [Why aineo](#why-aineo)
- [Use cases](#use-cases)
- [The office](#the-office)
- [Quick start](#quick-start)
- [The layout](#the-layout)
- [Installation in detail](#installation-in-detail)
- [Keys](#keys)
- [The changes pane](#the-changes-pane)
- [Find a file](#find-a-file)
- [Explain, fix and write code](#explain-fix-and-write-code)
- [Run your services](#run-your-services)
- [What Claude tells aineo](#what-claude-tells-aineo)
- [Settings](#settings)
- [The activity indicator and tmux](#the-activity-indicator-and-tmux)
- [Health check](#health-check)
- [Development](#development)
- [License](#license)

## Why aineo

- **It is Claude Code itself.** aineo runs Claude Code's own interactive CLI
  in a Neovim terminal, not a re-implementation of it: your account, your
  settings, its slash commands, its permission prompts. aineo answers none of
  Claude Code's questions; every dialog stays yours to answer.
- **Write in Vim, read at a glance.** Input is an ordinary buffer for your
  next message, kept as a draft until `\s` sends it, also while Claude is in
  a turn. Above it, the Agent Report lists what Claude says it is doing, one
  timed line a report, through a tool aineo gives it.
- **See every change before you commit it.** The changes pane lists the files
  changed since the session began, the session's commits, what landed in your
  working branch and the work of the other worktrees, each file's diff a key
  away. Agents that work in worktrees report them, and the pane shows that
  work too.
- **An explorer that knows what Claude touched.** A tree of the folder Claude
  works in, with git's marks, the lines added and removed, diagnostics,
  unsaved edits, and a `✦` on every file Claude's session touched.
- **Parallel sessions in tabs.** Each tab page runs a Claude Code session of
  its own, with panes of its own; the tab line shows which ones are working
  and which stopped while you were away.
- **Your services beside Claude.** The run pane stacks the dev servers and
  watchers you start, and Claude can read their output, filtered, without you
  copying a line of it. A shell you share with Claude, and the buffers you
  have open, it can read the same way.
- **Code walkthroughs in your editor.** Ask Claude to walk you through a
  change: its plan shows in a pane, and each step opens a file with the
  explanation above the lines it is about. A key moves to the next step.
- **Explain, review and write code in place.** `\v` explains the code of a
  buffer, `\vi` looks for potential issues, `\Vf` proposes a fix you accept
  or reject, and `\w` writes code for a request, each shown over your code.
  They ask a Claude Code of their own, never the one in your session, and
  each request is billed as your Claude Code usage is.
- **The office.** An animated office acts out what Claude Code and its
  subagents are doing, from the transcripts Claude Code already writes
  ([The office](#the-office)).
- **A plain Neovim plugin.** It works with no `setup()` call; every key is
  also a `<Plug>` mapping and an `:Aineo` command; `:checkhealth aineo`
  reports what is wrong, key collisions included; `\?` shows a cheatsheet of
  every key.

## Use cases

- **Review what Claude changed before you commit.** `\g` shows the changes
  pane. Choose Uncommitted, Session work or a commit, and Enter on a file
  shows its diff beside the list; once a diff is open it follows the cursor
  down the files, and `F` widens it to the whole file. `\<CR>` opens the file
  for editing when you want to change something yourself.
- **Work on several tasks at once.** `\T` opens a tab with a Claude Code
  session of its own for each task. The tab line spins `◒` `◓` beside the
  ones working and shows `●` on those that stopped while you were in another
  tab; `\1` to `\9` move between them.
- **Let Claude read your dev server.** Start it with `\x` (`npm run dev`,
  say), or ask Claude to start it, which Claude Code asks your approval for
  every time. When something breaks, ask Claude to look: it reads the
  process's output with `run_output`, filtered by a pattern, with no log
  pasted by hand.
- **Follow agents that work in worktrees.** Claude Code and its subagents
  report each worktree and branch they work in. The changes pane lists that
  work in its `Reported` section, commit by commit, and shows what an agent
  has not committed yet while it works.
- **Understand code you did not write.** After an implementation, ask Claude
  for a walkthrough and step through it with `\vn` and `\vp`. On an
  unfamiliar file, `\v` puts an explanation above each part, `\vi` the
  potential issues; `\vm` marks the ones that matter and `\s` sends them to
  your session.
- **Point Claude at the right thing.** In the explorer, `@` pastes `@path`
  into Claude's prompt; in Input, select lines and `\s` sends those alone.
- **Keep an eye on the agents at a glance.** Leave the panes column for a few
  minutes, or press `\O`, and the office shows who types, who reads, who
  waits for subagents, and who stands with a hand up because Claude Code is
  asking for your permission.

## The office

![The office over aineo's layout: Claude Code asks for permission on the left, and the subagent that asked raises its hand in the office](https://raw.githubusercontent.com/mathiasbrito/aineo-office/main/assets/office-in-layout.png)

The office is a screensaver for your tab's Claude Code. Leave the panes column
of the layout alone for three minutes, or press `\O`, and an animated office
covers it: Claude Code is a jelly bean at a desk and each subagent is another,
its name plate giving its type. They type while a tool call runs, read at the
file cabinet, raise a hand when Claude Code asks you for permission, and get a
coffee or nap on the sofa when there is nothing to do. The office reads only
the transcripts Claude Code already writes: it calls no Claude and spends no
token.

**We recommend installing it with aineo.** It is a plugin of its own,
[aineo-office](https://github.com/mathiasbrito/aineo-office), with its own
help, packs of art you can make and share, and a README; install it beside
aineo:

```lua
{ 'mathiasbrito/aineo', version = '*', lazy = false },
{ 'mathiasbrito/aineo-office', version = '*', lazy = true },
```

aineo keeps the office's commands (`:Aineo office` and its words), its key
`\O` and its settings (`office` in aineo's configuration). Without
aineo-office each says, in one line, that the office is not installed, and
does nothing else; `:help aineo-office` has the details. The office draws two
pixels to a cell, so it needs `'termguicolors'`.

## Quick start

### Requirements

- Neovim 0.12 or newer. aineo is tested on the newest Neovim release only.
- Claude Code installed and signed in: the `claude` command must run from
  Neovim's `PATH`. The help records the Claude Code versions aineo was
  measured on (`:help aineo-install`); it states no minimum.
- `git` 2.36 or newer, for the changes pane.
- Optionally, a file picker for `\f`: snacks.nvim, fzf-lua, telescope.nvim or
  mini.pick. With none installed, `\f` lists the files through
  `vim.ui.select()`.

### Install

With [lazy.nvim](https://github.com/folke/lazy.nvim), aineo and the office:

```lua
{ 'mathiasbrito/aineo', version = '*', lazy = false },
{ 'mathiasbrito/aineo-office', version = '*', lazy = true },
```

aineo is loaded at startup (`lazy = false`) so that it can open its layout as
Neovim starts; lazy.nvim loads the office the first time aineo asks for it.
[Installation in detail](#installation-in-detail) tells how to pin a release
and set options.

> [!TIP]
> Setting up Neovim from zero? [mathias-dotfiles/nvim](https://github.com/mathias-dotfiles/nvim)
> is a complete configuration built on lazy.nvim, with aineo and the office
> already in it. Clone it to `~/.config/nvim` and start from there; its
> README lists what it needs.

### First launch

```sh
cd ~/projects/demo
nvim
```

A bare `nvim` opens the layout and starts Claude Code in the folder Neovim
started in. Claude Code's own questions, such as whether to trust the folder,
are answered in its terminal. The session is kept for the folder: the next
`nvim` there resumes it. Neovim given a file, as `nvim notes.md`, starts as
usual, and `\o` opens the layout by hand.

### The first keys to learn

aineo's keys follow a prefix, `\`, in Normal mode. In Claude's terminal and
in Insert mode, `<C-\>` followed by the same letters does the same for most
of them: `<C-\>i` leaves Claude's terminal for Input.

| Keys | Does |
|---|---|
| `\c` | moves to Claude's terminal, ready to type |
| `\i`, `\s` | move to Input; send what you wrote there to Claude |
| `\g` | shows the changes pane: what changed, with a diff of each file |
| `\e` | moves into the explorer |
| `\T` | opens a tab with a Claude Code session of its own |
| `\?` | shows a cheatsheet of every key |

`:help aineo` is the reference: the layout, every command and mapping, the
settings and the limits. `:checkhealth aineo` checks your setup: the Neovim
version, whether `claude` runs, your settings, your keys and the office.

## The layout

Claude Code's own interactive CLI runs in a terminal on one side of the
screen, the left by default. Across from it, a column of panes you switch
between: the Agent Report, which shows what Claude says it is doing, above an
Input buffer where you write your next message; what changed in your
repository; a shell; and the services you run. By default the explorer is a
column of its own at the far right, and the files you open land in a column
beside it. Each tab page is a session of its own, and a tab line
tells which ones are working.

```
 1: Fix the login ◒    2: Add tests ●    3: Notes
+----------------+----------------+----------------+-----------+
| Claude Code    | Agent Report   | lua/auth.lua   | Explorer  |
| (terminal)     | 10:42 [start.. |                | ▾ lua/    |
|                | 10:51 [done].. | a file, or a   |   auth..  |
| your prompt    +----------------+ diff of one,   | ▸ tests/  |
| and its        | Input          | opened by \f,  | README.md |
| dialogs        | \s sends it    | Enter or gf    |           |
+----------------+----------------+----------------+-----------+
```

`:Aineo layout swap` mirrors Claude Code's column and the panes column, live
and in every tab: the panes column on the left, Claude Code next to it, the
file column and the explorer staying where they are. `:Aineo layout mirror`
flips the whole row end to end, the explorer column going to the other edge
and the file column with it (explorer, files, panes, Claude Code), and back
when run again. `:Aineo layout left` and
`:Aineo layout right` name the side, and the setting `layout.claude_side` is
where a lasting choice lives:

```
+----------------+----------------+----------------+-----------+
| Agent Report   | Claude Code    | lua/auth.lua   | Explorer  |
| 10:42 [start.. | (terminal)     |                | ▾ lua/    |
| 10:51 [done].. |                | a file, or a   |   auth..  |
+----------------+ your prompt    | diff of one,   | ▸ tests/  |
| Input          | and its        | opened by \f,  | README.md |
| \s sends it    | dialogs        | Enter or gf    |           |
+----------------+----------------+----------------+-----------+
```

`layout.explorer_column` (`'right'` by default, `'left'`, or `false`) keeps the
explorer always visible, as a fourth column the full height of the screen at
the far side you name, whichever side Claude Code is on; `layout.explorer_width`
sets its width, a share of the screen's width (a number strictly between 0 and
1, a quarter by default, never fewer than 40 columns) or a whole number of
columns. `\e` then moves the cursor into it and is never a toggle, and
`:Aineo layout swap` leaves it where it is; `\E` turns it on and off at will,
in every tab, for the session. The file column opens on the Claude side of the
panel a file was picked from: a file picked in the explorer opens beside it, on
its inner side, and a file picked in the panes column (the changes pane, the
explorer pane, the walkthrough pane) opens between Claude Code and the panes;
a file the finder or the agent opens, or one opened from Claude's window or
Input's prompt, leaves the file column where it is, and with none open
`layout.file_beside_explorer` says where it opens. With the
explorer on the left:

```
+-----------+----------------+----------------+----------------+
| Explorer  | lua/auth.lua   | Claude Code    | Agent Report   |
| ▾ lua/    |                | (terminal)     | 10:42 [start.. |
|   auth..  | a file, or a   |                | 10:51 [done].. |
| ▸ tests/  | diff of one,   | your prompt    +----------------+
| README.md | opened by \f,  | and its        | Input          |
|           | Enter or gf    | dialogs        | \s sends it    |
+-----------+----------------+----------------+----------------+
```

Panels, which are all the windows of the layout that show no file, take no
room for line numbers, sign column or fold column: only the thin separator
between windows is left. A file keeps your own settings wherever it shows.
`\tn` brings the numbers back in every panel at once and takes them out again;
`layout.panel_numbers = true` starts with them shown.

With `layout.explorer_column = false` there is no explorer column: three
columns, the file column between Claude Code and the panes, and `\e` shows the
explorer as a pane:

```
+--------------------+--------------------+--------------------+
| Claude Code        | lua/auth.lua       | Agent Report       |
| (terminal)         |                    | 10:42 [started] .. |
|                    | a file, or a diff  | 10:51 [done] ..    |
| your prompt and    | of one, opened by  |                    |
| its dialogs        | \f, Enter or gf    +--------------------+
|                    |                    | Input              |
|                    |                    | \s sends it        |
+--------------------+--------------------+--------------------+
```

On a screen taller than wide the layout lies in bands, each the whole width:
the panes column and the explorer column beside it at the top, the file band
between while a file or a diff is open, and Claude Code at the bottom. With no
file open the two bands take half the rows each; with one, about a quarter,
a third and the rest. `layout.orientation` is `'auto'` by default, turning the
layout as the screen turns, or `'horizontal'` or `'vertical'`;
`:Aineo layout vertical`, `horizontal` and `auto` switch every tab live. Swap
puts Claude Code at the top and mirror flips the whole stack, the explorer to
the other side of its band:

```
+---------------------------+----------+
| Agent Report              | Explorer |
+---------------------------+  (tree)  |
| Input                     |          |
+---------------------------+----------+
| lua/auth.lua, a file or a diff       |
+--------------------------------------+
| Claude Code (terminal)               |
|                                      |
+--------------------------------------+
```

The panes column shows one pane at a time, each behind a key; the run
pane stacks one window per process, each with a winbar naming the command
and its state:

```
 \pa  agent          \g  changes         \pt  terminal    \x  run, \X  shell
+----------------+  +----------------+  +-------------+  +----------------+
| Agent Report   |  | files          |  | your shell  |  | vite — running |
|                |  |  * M auth.lua  |  |             |  |                |
|                |  |    ? notes.md  |  | $ _         |  +----------------+
+----------------+  +----------------+  |             |  | api — running  |
| Input          |  | commits        |  |             |  |                |
|                |  | Uncommitted    |  +-------------+  +----------------+
+----------------+  | Session work   |                   | shell          |
                    | a1b2c3 Fix ... |                   |                |
                    +----------------+                   +----------------+

 \e  explorer
+--------------------+
| ~/project  ·  ...  |
| ▾ • lua/           |
|     M init.lua     |
| ▸   tests/         |
|   ? notes.md       |
+--------------------+
```

- **Tab line.** One title for each tab page, `<number>: <session name>`, and
  after it `◒` and `◓` in turn while that Claude works, `●` once it stopped
  while you were in another tab.
- **Claude terminal.** The real Claude Code CLI. aineo answers none of its
  questions: permission prompts and dialogs are yours to answer there.
- **File column.** Files you open, and the diffs the changes pane shows, take
  a column beside the explorer column when picked in it, or between Claude's
  terminal and the panes column when picked in the panes column or without an
  explorer column. `\f` finds a file to open there, leaving the column where
  it is.
- **Agent pane.** The Agent Report over Input.
  - *Agent Report.* Claude Code calls a report tool aineo gives it, and each
    report shows as a line: time, status (`started`, `progress`, `blocked`,
    `done`, `failed`), task and summary. Reports are kept per session. A path
    in a report opens at its line on a double-click, and a web link opens
    from the keyboard with `gx`. A link to a text file opens in the middle
    column, in Claude's terminal too, on a double-click or `gx`; anything
    else, such as an image, opens with your system.
  - *Input.* A buffer for your next message. `\s` sends it to Claude, also
    while Claude is in a turn, and the text is kept as a draft until you send
    it. In Visual mode `\s` sends the selection alone.
- **Changes pane.** In place of the Report and Input: the files that changed
  in your repository since the session began, above its commits, what landed
  in your working branch and the other worktrees, with a diff of each file.
- **Terminal pane.** A shell in the panes column.
- **Run pane.** The services you run while you develop, a backend and a
  frontend with watch, say, each in a terminal of its own, stacked in the
  panes column.
- **Explorer pane.** `\e`: the folder Claude works in as a tree, folders
  first, with git's marks, over the panes column's whole height. It shows
  guides, file icons when mini.icons or nvim-web-devicons is installed,
  the number of changes in each folder, the lines added and removed in each
  changed file, the files Claude's session touched marked `✦` (flashing as
  they join), unsaved edits `●`, diagnostics counts, and a chain of folders
  with one folder each on one line.
- **Walkthrough pane.** `\pw`: the plan of a code walkthrough Claude gives
  you, in the Report's place, Input below it: what the walkthrough is about,
  what it covers, its steps with the one on show marked, and the concepts each
  step introduces. Enter on a step asks Claude to go there.
- **Tabs.** Several Claude Code sessions in one Neovim, one in each tab page,
  each with its own panes.

## Installation in detail

`version = '*'` takes the newest release tag (`vX.Y.Z`). The next start of
Neovim clones aineo by itself, and `:Lazy update` moves it to a newer release
when one is tagged. To stay on one release, give a `tag`, such as
`tag = 'v0.2.53'`, in place of `version`. To get the same commit on another
host, commit lazy.nvim's `lazy-lock.json` with the rest of your configuration
and run `:Lazy restore` there.

aineo works without a `setup()` call. It has to be loaded at startup for
the autostart: loaded later, it maps its keys but opens nothing. The
autostart does not run when Neovim is given a file, a command, standard
input, no user interface or a session restored by a plugin, nor inside
aineo's own terminals; `autostart = false` turns it off (see
[Settings](#settings)).

To configure aineo, set `vim.g.aineo` in the spec's `init` function, which
runs before the plugin loads:

```lua
{
  'mathiasbrito/aineo',
  version = '*',
  lazy = false,
  init = function()
    vim.g.aineo = { autostart = false }
  end,
},
{ 'mathiasbrito/aineo-office', version = '*', lazy = true },
```

Then run `:checkhealth aineo` (see [Health check](#health-check)). `<S-CR>`
in the changes pane needs your terminal to tell Shift+Return from Return (see
[The changes pane](#the-changes-pane)); `\<CR>` needs nothing.

## Keys

Each panel's table below lists the keys that act in it or open it. Those
that start with `\` sit behind the prefix, in Normal mode. In Terminal mode
and in Insert mode, `<C-\>` followed by the same letters does the same for
every key but `\s`, `\?` and those that start with `v`, `V`, `w` or `W`:
`<C-\>i` moves to Input, `<C-\>c` to Claude, `<C-\>x` runs a command.

Each prefix key is a `<Plug>` mapping too, such as `<Plug>(aineo-send)`, and
most are a subcommand of `:Aineo` as well, such as `:Aineo send`; the
cheatsheet, `\?`, shows the command beside each key that has one. The changes
pane's own keys (`s`, Enter, `j`/`k`, `l`, `h`, `gf`, `<S-CR>` and `F`) are
keys of the pane's buffers alone, with no prefix, no `<Plug>` mapping and no
subcommand, and so are the explorer's. `\` is also Neovim's default leader;
`:checkhealth aineo` warns when the leader or a mapping of yours collides
with aineo's keys.

### Global

| Keys | Does |
|---|---|
| `\o` | opens or restores the layout |
| `\f` | finds a file under the folder the explorer shows (a worktree when the changes pane shows one alone, else the folder Claude works in) and opens it in the file column, revealing it in the explorer when that shows |
| `\T` | opens a tab with a Claude Code session of its own |
| `\1` to `\9` | move to the tab page of that number |
| `\Q` | closes the current tab; on the last aineo tab, quits Neovim as `:qa` does |
| `\S` | lists Claude Code's sessions for the folder and opens the one you pick |
| `\N` | starts a new Claude Code session |
| `\v`, `\V` | explain the code of the file, or in Visual mode of the selected lines: `\v` hands Claude the code alone, `\V` lets it read the project too |
| `\vi`, `\VI` | the same, asking for potential issues instead of explanations (`\vi` the code alone, `\VI` with the project readable) |
| `\VV`, `\VVI` | the deep versions of `\V` and `\VI`: a float with the whole prompt to edit opens first, then the request runs with higher effort |
| `\Vf`, `\VVf` | propose a fix for the issue on the cursor's line, shown over the code, the buffer read-only, until you accept it with `\Va` (one undo step, no file written), reject it with `\Vr`, or see it as a diff with `\Vd`; `\VVf` opens the float to edit the prompt first; `\Vf` on unchanged code shows the fix kept from before |
| `\w`, `\W` | write code for a request: in Normal mode a float asks for it and the code goes below the cursor's line, or in its place when that line is blank; in Visual mode the selected lines are the request, sent at once, and the code replaces them. `\w` asks the cheapest model with the file alone, `\W` a stronger one at a higher effort that may read the project. The code shows as a fix does and has keys of its own: `\Wa` accepts it, `\Wr` rejects it, `\Wd` shows the diff |
| `\WW` | write code as `\W` does, the code allowed to change other places of the file too (an import at the top, a variable outside the function): each change is a proposal of its own, `]w` and `[w` move between them, `\Wa`, `\Wr` and `\Wd` act on the one under the cursor, `\WA` accepts all those left as one undo step, `\WR` rejects them |
| `\WT` | in a source: lists the tests worth writing for the code around the cursor (the function or method, else the class, or the selected lines) in a checklist (`x` or `<Space>` marks, `a` marks all, `<CR>` writes, `q` cancels) and writes those chosen into its test file as proposals; in a test file: writes the test of a requirement, the selected lines or one typed in a float |
| `\WI` | in a test file: writes the code that makes the test under the cursor pass, as proposals in its source, shown in the window above |
| `\Wt` | shows or hides the test window, the source's test file below it, which follows the source; in it `\Wp` corrects the test file's path and `\Wn` shows the next one found |
| `\Ws` | while written code shows: type how to change it, and it is asked for again in place of the proposals left |
| `\vc` | cleans the buffer of everything the `\v`, `\V` and `\w` keys added (answers, marks, a fix or written code, requests that run, kept answers), leaving its text and undo history as they were |
| `\pw` | shows the walkthrough pane, the plan of the walkthrough Claude gave you, and moves into it (Enter there asks Claude to go to the step under the cursor) |
| `\vn`, `\vp`, `\vq` | while a walkthrough step is shown (see [What Claude tells aineo](#what-claude-tells-aineo)), ask the agent for the next step, the previous one, or the end, which also clears its bands; `\vc` clears them too, sending nothing |
| `\Vq` | ends the walkthrough as `\vq` does, and asks the agent to write the whole walkthrough as an HTML file and a PDF in `walkthrough.record_folder` under Claude's folder, the walkthrough plan on the first page, then every step of the plan in full, those you did not reach too, each with its explanation and the code it marked; aineo tells you when the record is there |
| `\vm` | marks the issues on the cursor's line (on each selected line in Visual mode), or unmarks them; `\s` then sends the marked issues to Claude |
| `]v`, `[v` | jump to the next and the previous explanation or issue of the buffer |
| `\z` | zooms the window of the panes column the cursor is in, and gives the heights back when pressed again |
| `\Z` | zooms the window the cursor is in to the whole tab page, and gives the sizes back when pressed again |
| `\tn` | shows or hides the line numbers, sign column, fold column and status column of every panel, in every tab, for the session (`layout.panel_numbers` sets where it starts); Claude Code's window alone has `\tcn` (`:Aineo panel-numbers`, `<Plug>(aineo-panel-numbers)`) |
| `\E` | turns the explorer column on and off in every tab at once, for the session: on at the side `layout.explorer_column` names, else the side it last used, else the left; off, `\e` shows the explorer as a pane again (`:Aineo explorer column`, `<Plug>(aineo-explorer-column)`) |
| `\O` | shows the office, an animation of your Claude Code at work over the panes column, which also shows by itself after `office.idle_ms` without the cursor in the panes column; the cursor entering a window it covers closes it. A report that comes in shows as a card in its corner |
| `\?` | shows a cheatsheet of aineo's keys over the panes column, in two colourful columns when it is wide enough: each key as you type it, what it does and, dimmed, the `:Aineo` command that does the same. `q`, `<Esc>` or `\?` closes it, and the column is as it was; it and the office never show together. `:help aineo-cheatsheet` has the details |

`\z` gives the right-column window with the cursor the column's whole height,
in every pane, and the other windows of the column shrink to a line or so;
`\z` again gives every window the height it had.

`\Z` gives the window with the cursor, in any window of an aineo tab, every
column and row it can: the other windows shrink to slivers that stay open and
visible; `\Z` again gives every window the size it had. `:Aineo zoom full`
and, in Terminal mode, `<C-\>Z` do the same.

### Claude terminal

| Keys | Does |
|---|---|
| `\c` | moves to Claude's terminal, in Terminal mode |
| `\tcn` | hides or shows the line numbers of Claude's window |

### Agent pane

| Keys | Does |
|---|---|
| `\pa` | shows the agent pane and moves to the Report |
| `\r`, `\i` | move to the Report, to Input |
| `\s` | sends Input to Claude (in Visual mode, in Input, the selection alone); in a window whose buffer has issues marked with `\vm`, sends those instead |

### Changes pane

| Keys | Does |
|---|---|
| `\g` | shows the changes pane and moves to its commits; inside the pane, switches between the default view and the worktree or branch shown alone |
| `s` | in either window of the pane: picks a worktree or a branch to show alone |
| `j`, `k` | in the commits window: the line under the cursor chooses which files the files window lists; in the commit graph, they go from commit line to commit line, over the graph's own lines, and take a count |
| `t` | in the commits window: shows the commit graph of every branch in place of the sections, and the sections again (Vim's `t{char}` is not available there) |
| Enter | in the files window: shows the file's diff in the file column and moves there; in the commits window: on Uncommitted, Session work, a commit or the Landed heading, shows that whole diff |
| `l` | in the commits window: moves the cursor to the files window, the line under the cursor still chosen |
| `<BS>` | in the files window: moves the cursor back to the commits window, onto the line that chose the files listed |
| `j`, `k` | in the files window, while a diff is open in the file column: the diff of the file under the cursor follows the cursor there, which stays where it is; headings and notes show nothing new; with no diff open, nothing opens |
| `l`, `h` | in the files window: show the diff at once against the file's previous version, against `HEAD`, and choose which of the two follows the cursor; the cursor stays on the list |
| `<BS>` | in a diff of the file column: moves the cursor back to the files window, onto that file's line (showing the changes pane first when another pane is on screen) |
| `gf` | in the files window: opens the working tree's file, or, under a commit, the file as that commit has it |
| `\<CR>`, `<S-CR>` | in the files window: open the file for editing, in the working tree it belongs to |
| `F` | in a diff: reads it again with the whole file as context, and back to three lines |
| `q` | in either window of the pane: closes the file column, the diff and the file shown there (such as one opened with `<S-CR>` or `gf`), the cursor staying in the pane; a file with unsaved changes keeps it open and aineo says so; with none open it does nothing and starts no recording. `:Aineo diff close` (`<Plug>(aineo-diff-close)`, mapped to no key by default) closes the diff alone, from any window of the tab |
| `<Tab>`, `<S-Tab>` | in either window of the pane: show the next or the previous project of the tab, wrapping (a tab holds several only once Claude Code works in more than one repository) |
| `X` | in either window of the pane: closes the project shown, unless it is the session's |

### Terminal pane

| Keys | Does |
|---|---|
| `\pt` | shows the terminal pane and moves into the shell, in Terminal mode |
| `S` | in Normal mode in the shell, or in a `\X` shell of the run pane: shares it with Claude, which can then read it with `terminal_output`, or stops sharing it; the window's winbar says `shared with Claude` while it is shared. `:Aineo terminal share` and `:Aineo terminal unshare` do each half |

### Run pane

| Keys | Does |
|---|---|
| `\x` | asks for a command and runs it in the project folder, in a terminal of the run pane; with processes running and the cursor elsewhere, shows the stack |
| `\X` | adds an interactive shell to the run pane |

### Explorer pane

| Keys | Does |
|---|---|
| `\e` | shows the explorer, a tree of the folder Claude works in, and moves into it; with the explorer column on (`layout.explorer_column`, `'right'` by default), moves into it instead, which is always visible and not a toggle; with `false`, `\e` shows the pane |
| `l`, Enter | in the tree: unfold or fold a folder; on a file, Enter opens it in the file column and moves there, `l` shows it there and keeps the cursor in the tree |
| `<C-l>` | in the tree: shows the file as `l` does and turns the file focus on, which closes the panes column (Report, Input and whichever pane shows) and gives its width to the file column, Claude's column and the explorer keeping theirs, every file opened after it keeping that; with no file column open it only arms the focus (nothing moves or resizes) and the file shown starts it, taking the width the panes column had; on a folder it only turns the focus on; in the explorer pane (in the panes column) it does what `l` does and turns nothing on; with it on, `<C-l>` on any line (or `:Aineo focus`, `<Plug>(aineo-focus)`) brings the panes column back as it was, views included. Only your own pane keys (`\r`, `\i`, `\g`, `\pa`, `\pt`, `\pw`, `\x`, `\o`) end the focus too; what the agent does, its run tools included, does not. It belongs to the tab; no key outside the explorer is mapped to it |
| `<M-l>` | opens the file or folder under the cursor with the operating system's default application (a folder in the file manager), never in Neovim: the layout, the file column and the cursor stay as they are; aineo says so, once, when the system cannot open it |
| `h` | folds the folder, or the folder above |
| `q` | closes the file column, the cursor staying in the tree, on its line, and the columns taking the widths `:q` gives them; a file with unsaved changes keeps it open and aineo says so; with the file focus on it ends the focus too and the panes column comes back; with no file column open it does nothing |
| `@` | pastes `@path ` into Claude's prompt, with no Enter |
| `I`, `H`, `f`, `R` | show ignored files, hide dotfiles, filter by path, read again |
| `s` | picks the worktree or branch shown, the same pick as the changes pane's `s` |

A file opened with `\f` is revealed in the explorer when it shows: its folders unfold, the explorer's window scrolls to the line and its own cursor goes there, while the cursor stays in the file. Entering a file any other way moves no cursor. While the explorer shows a worktree, a file of the folder Claude works in that you open (with `:e`, `\f` or a picker) takes the explorer back to that folder and follows the file there; the changes pane keeps its view, and the explorer shows the focused work again at its next change.

What the tree shows besides the names, each a look that `explorer.*` turns off (see [Settings](#settings)), display only, so the keys read the same lines:

| Look | Shows |
|---|---|
| Footer | on the window's bottom rows, one item a line: the folder, its branch, a summary (`2 changed · 1 new`), the toggles and the filter; a line with nothing to say is left out, a window shorter than 12 rows shows the folder alone, and a long line is cut from its start; each line has a highlight group of its own (`AineoExplorerFooterTitle`, `AineoExplorerFooterBranch`, `AineoExplorerFooterSummary`, `AineoExplorerFooterToggles`, `AineoExplorerFooterFilter`); the tree scrolls past it, the cursor kept above it |
| `explorer.guides` | `│ `, `├ ` and `└ ` over the indent, in `AineoExplorerGuide` |
| `explorer.icons` | the file's icon, from mini.icons (set up) or nvim-web-devicons, never a dependency |
| `explorer.counts` | `•N` after a folder holding changes; `+added −removed` at the right of a changed file (one `git diff --numstat` per read) |
| `explorer.dim` | the names of unchanged files dim while a changed file shows |
| `explorer.compact` | a folder holding a folder alone folds onto one line with it, `lua/aineo/explorer/`; `l`, Enter, `h` and `@` act on the deepest |
| `explorer.diagnostics` | `E2 W1` at the right of a loaded file |
| always on | `✦` before the files in Claude's work (`AineoExplorerClaude`; the line flashes in `AineoExplorerClaudeFlash` for 1.5 s as a file joins); ` ●` after the name of a file with unsaved edits (`AineoExplorerModified`) |

## The changes pane

`\g` shows two windows in place of the Report and Input. The upper one lists
the files that changed in your repository since the session began, committed or
not,
one per line with a letter for the kind of change (`A` added, `M` modified,
`D` deleted, `R` renamed, `?` new and untracked) and a `*` on a file you saved
from this editor. The lower one lists Uncommitted and Session work, then the
session's commits, then what landed in your working branch, then each other
worktree of the repository with its own Uncommitted and its commits. The
line under the cursor
chooses what the upper window lists. aineo never fetches: what landed is what
your repository last knew.

Each commit line reads `<id> <author and age> <subject>`: the author and age
fill a column 20 cells wide whatever the name (a long name is cut with `…`, the
age never is), so the subjects line up. The age is `now`, then `<n>m`, `<n>h`,
`<n>d`, `<n>w`, `<n>mo` (30 days) or `<n>y` (365 days) since the commit was
written. `l` in the commits window moves to the files window, with the choice
kept, and `<BS>` there moves back to the line that made it.

`t` in the commits window shows the commit graph instead of the sections, as
`git log --graph --all --abbrev-commit --date=relative` draws it, each commit
as `<graph> <id> - (<age>) <subject> - <author> (<names>)`:

```
* 1a2b3c4 - (3 hours ago) Add the report - Ada (HEAD -> main)
| * 5d6e7f8 - (2 days ago) Fix the build - Grace (origin/fix)
|/
```

`j` and `k` go straight from commit to commit, with a count, and the cursor
never rests on a line of the graph alone; the commit under the cursor lists
its files in the files window, and `l`, `<BS>` and Enter work on it as on any
commit. `t` again shows the sections as they were. The graph draws the newest
1000 commits (`changes.graph_limit`) and says when older ones are not shown;
it is read again as the repository changes, the cursor kept on its commit.
Every part takes its colour from your colour scheme, through the
`AineoChangesGraph*` groups and `AineoChangesCommitId`.

- **Projects.** When Claude Code works in a repository other than the one it
  started in, that repository joins the tab as a project, with a changes pane
  of its own and a line of tabs over the commits window (` name count `, the
  count the files of its Session work). A repository joins when the session's
  transcript shows an `Edit`, `Write` or `NotebookEdit` of a file in a
  checkout of it, or when an agent reports a worktree of it with a branch
  (`announce_work`; a report with no branch for a checkout of a repository
  that is not a project joins nothing, and its answer says so); aineo
  says so and leaves the view where it is. `<Tab>` and `<S-Tab>` choose a
  project, `X` closes one other than the session's, and aineo closes one
  whose folder is gone, a removed worktree's, saying so once and deleting
  nothing in git; at most 8 are held, kept
  with the session (a fork, or a session a `continued-in` line names, carries
  them too), and a walkthrough may show any
  file of a project, changed or not, a file of another project shown as
  `<project>: <path>` in the plan. The base of a project is `HEAD` when it
  joined, which the `Against:` line calls `first touched`.
  `:help aineo-changes-projects` has the details.
- **Look at a change.** Enter on a file shows its diff in the file column,
  and the cursor goes there; in the commits window, Enter on Uncommitted,
  Session work, a commit or the Landed heading shows the whole diff of that
  choice. Once a diff is open, moving the cursor in the files window shows
  the diff of the file under it, so you can go down the files with the diff
  following; with none open, moving opens none, and `q` stops the following;
  `l` and `h` choose the diff against the previous version or against `HEAD`
  and show it at once, and the cursor stays on the list. `<BS>` in the diff
  moves back to the list, onto that file's line. `F` in a diff widens its
  context to the whole file and back. `q` in the pane closes the diff and any file in
  the file column.
- **See what a diff compares against.** The second line of the files window,
  `Against: <left> → <right>`, and the bar at the top of every diff window,
  `<left> ↔ <right>  <path>`, say both sides of the diff: the abbreviated id of
  the commit it runs from, the branches, remote-tracking branches and tags
  that point at it (up to three), and where it came from, one of `reported
  base` (what an agent reported), `merge base with <ref>` (what aineo worked
  out for a worktree or branch), `session start` (Session work's commit),
  `HEAD` (Uncommitted) or `parent` (a commit's first parent, `empty tree` for
  a root commit); the right side is `working tree` when the diff reads files
  on disk, else the commit it reads. The ids show first, the names once git
  has told them, and again when a branch or tag moves; while a commit is
  being read the side says its words alone, and a branch not read yet says
  `reading…`.
- **Open a file.** `gf` opens the working tree's file in the file column;
  under a commit it shows the file as that commit has it, read-only.
  `\<CR>` and `<S-CR>` open the file for editing in the working tree its line
  belongs to: another worktree's file in that worktree, a branch's file in the
  worktree that has the branch checked out.
- **Show one worktree or branch alone.** `s` offers the other worktrees and
  the local branches, and shows the one you pick alone, a worktree with its
  own Uncommitted line; `\g` in the pane switches back to the default view
  and forth again, keeping what you chose.
- **Work Claude reports.** Claude Code and its subagents tell aineo of each
  worktree they work in and every branch they work on there, each with the
  commit it started from (see [What Claude tells aineo](#what-claude-tells-aineo)), and the pane shows
  that work as its focused view. The default view then starts with a
  `Reported` section, a tree: each task's label and age, its worktrees
  below, indented, and each worktree's branches below them, a `*` on the
  one checked out, `from` and its base, and below each branch its commits
  from that base to its tip, newest first, as the commit lines elsewhere
  (at most 20, then `… N more`); the cursor, Enter, `l` and `<BS>` work on
  them as on any commit line. Enter on a label shows all its
  work; on a worktree, that worktree alone; on a branch, its commits since
  its base, plus the worktree's uncommitted changes when that branch is
  checked out there; under a checked-out branch, an `Uncommitted` line
  shows that worktree alone with its uncommitted work chosen; the explorer
  follows. A branch reported in your own worktree, while you have it checked
  out, gets the same view, `Worktree <folder> (<branch>) · yours`: its
  commits since the reported base and your uncommitted changes, `\g`
  switching between it and the default view. Every other worktree, reported or
  found by git, has its own `Uncommitted — <folder> (<branch>)` line first
  under its heading: the files the agent changed and has not committed yet,
  staged, unstaged and untracked, each with its diff from that worktree's
  `HEAD`, read again at each refresh, and watched while it is chosen and the
  pane shows (on Linux only its top folder at once: a subfolder's change,
  and what the agent stages, show at its next commit), so you can follow
  its work in flight.
  `s` lists the same tree first,
  then `[reported] All reported work`.
- **The remembered view.** For each Claude Code session, the pane keeps the
  worktree or branch you picked with `s`, the worktrees and branches Claude
  reported and whether the focused view or the default view showed. Quit and
  come back, reopen the
  tab or resume the session with `\S`, and the view is back; a worktree or
  branch that is gone is dropped. The line chosen in the commits window, the
  pane the panes column shows and the cursor are not kept.

`<S-CR>` reaches Neovim only when your terminal tells Shift+Return from
Return, which many terminals do only once asked for extended keys. Inside
tmux, set `extended-keys` to `on` (or `always`) in your tmux configuration;
if tmux does not recognise your terminal as one that sends them, add the
`extkeys` feature to `terminal-features`. In iTerm2, give Shift+Return a key
mapping (Settings, Profiles, Keys) whose action is "Send Escape Sequence"
with `[13;2u`. `\<CR>` does the same and needs none of this.

### Which branch the changes are counted from

The pane counts the work of another worktree or of a branch from its base,
the merge base with the *working branch*, so that what it lists is what a pull
request of that work into the working branch would hold. The working branch is
`changes.working_branch` when you set it, else the default branch of the remote
`origin`, which `origin/HEAD` names. Where that gives no base - neither is
set, the name names no commit, or the work shares no history with it - the
base is the merge base with the upstream of the branch your own worktree is
on.

That is why a worktree made from `dev` can show the difference against `main`:
when `origin/HEAD` points at `main`, `main` is the working branch, and
everything `dev` has that `main` lacks counts as that worktree's work. Check
what git has with:

```sh
git symbolic-ref refs/remotes/origin/HEAD
```

To count from another branch, either:

- **Point `origin/HEAD` at it**, in the repository you work in:

  ```sh
  git remote set-head origin dev
  ```

  The change is to your clone alone and moves nothing on the remote. The pane
  reads `origin/HEAD` again at each read of its lists, so it follows, with no
  restart. `git remote set-head origin --auto` puts it back to what the remote
  says. Other tools that read `origin/HEAD` see the new branch too.
- **Set `changes.working_branch`**, to `'origin/dev'`, say. It is a setting
  for every repository, which your configuration can choose by folder, and it
  is read when a tab's Claude Code starts: a tab that runs keeps the branch it
  started with, and a tab opened afterwards with `\T` takes the new one.

aineo never fetches, so the working branch is as your repository last knew it:
run `git fetch` to bring it up to date.

## Find a file

`\f` hands the search to the first of snacks.nvim, fzf-lua, telescope.nvim
and mini.pick that is installed (`find.picker` picks one by name), and opens
the file you pick in the file column, modifiable, from any window of the tab,
Claude's terminal included. With none installed it lists the files through
`vim.ui.select()`: the repository's tracked files and the untracked ones your
ignore rules leave in, or, outside a repository, a walk of the folder.

## Explain, fix and write code

`\v` asks a Claude Code of its own, never the one in your session, to explain
the code of the current file, and shows each explanation as virtual lines
right above the line it explains. In Visual mode only the selected lines are
explained. `\V` does the same and lets that Claude Code read the project with
`Read`, `Grep` and `Glob`, without asking, and no other tool; `\v` gives it
the code alone, with no tool. The prompt carries the buffer as it stands,
unsaved changes included. aineo starts one `claude` process for the request,
in the top of the repository, with the program of `claude.cmd` (its words
before the first flag, none of its flags), no MCP server, none of aineo's
settings, no session kept and only your own Claude Code settings, never the
project's (`--setting-sources user`), and it ends with the answer.

`\v` or `\V` again in Normal mode clears the explanations; while an
explaining request runs they stop it. `\vi` and `\VI` ask the same Claude Code
for the potential issues of the code instead (bugs, unhandled cases, error
handling gaps, security or performance risks, no remarks on style), shown the
same way in the accent of `DiagnosticWarn` with the label `issue`. Explanations
and issues are shown together, and each key toggles its own kind; a request of
each kind may run at once, and a key stops the request of its own kind alone.
Since `\v` starts `\vi`, `\vm`, `\vc`, `\vn`, `\vp` and `\vq`, and `\V` starts `\VI`, `\VV` and `\Vq`, Neovim waits
`'timeoutlen'` for a following key before it runs `\v` or `\V`. `:Aineo explain [issues] [tools]` with a range does the same, and `:Aineo
explain clear` what `\vc` does. The model is `explain.model`, `'sonnet'` by
default, and a request is stopped after `explain.timeout_ms`. If the text of
the buffer changes while Claude Code works on it (a write changes nothing),
nothing is shown: ask again.

For a hard question, `\VV` (explanations) and `\VVI` (issues) are deep
requests that you steer. A float opens in the middle of the editor holding the
whole prompt, with the file, language and lines filled in, ready to edit;
`<CR>` in Normal mode sends it, `q` or `<Esc>` cancels with nothing sent, and
`R` puts the default text back. The last text sent is remembered for each kind
and starts the next float, with the file and lines of its first line brought up
to date. There is one float at a time: leaving it closes it and keeps its text
as the draft of its kind. aineo adds to your text what you do not edit: which
file and lines are asked about, the rule that ties each item to its first
line, and the numbered buffer. The
request reads the project with the read-only tools, runs at `explain.deep_effort`
(`'high'`) with the model `explain.deep_model` (`'sonnet'`), and is stopped
after `explain.deep_timeout_ms`. Its answers are labelled `expl+` and
`issue+`, work with `]v`, `[v`, `\vm` and `\s` as the others do, and are kept
under a key that includes your text, so a different steer is a new request.

`\Vf` proposes a fix for the issue shown on the cursor's line (the marked one
when several are), asked of a Claude Code of its own with the read-only tools
at `explain.fix_effort` (`'high'`) with the model `explain.fix_model`
(`'sonnet'`), stopped after `explain.fix_timeout_ms`; `\VVf` first opens the
float above with the fix's own default text. Claude answers edits of this file,
each with the lines it replaces, and aineo places an edit only where those
lines are the lines it sent, byte for byte, at the lines named or at the one
other place they stand; otherwise the whole fix is refused and you are told
why. The fix shows over the code without changing it: the old lines hidden, the
new lines in their place in a green band, each edit explained above them in a
band of its own, labelled `why`. While it shows, `\Va` accepts it (checked
again, applied as one undo step, the file not written), `\Vr` rejects it and
`\Vd` shows it as a diff, the old lines struck through above the new. Only
`\Va` or `\Vr` removes it: the buffer is read-only while it shows, and if its
code changes anyway (`'modifiable'` set back on, a reload), the fix stays,
marked stale, `\Va` refuses and `\Vr` still rejects; an undo back to the old
lines lifts the mark. The issue stays, drawn at the top of the fix while its
line is hidden, and after `\Vr`; the fix is kept: `\Vf` on the same issue
while the file reads the same shows the fix asked last again at once, whether
`\Vf` or `\VVf` asked it, and `\VVf` asks anew. `\vc` (or `:Aineo explain clear`) cleans the buffer of all
of this. The groups are `AineoFix`, `AineoFixGutter`,
`AineoFixGutterFill`, `AineoFixOld`, `AineoFixWhy`, `AineoFixWhyGutter` and
`AineoFixWhyGutterFill`.

`\w` writes code for a request of yours. In Normal mode a float opens, empty,
for you to type the request (`<CR>` sends it, `q` or `<Esc>` cancels), and the
code goes below the cursor's line, or in its place when that line is blank (an
empty new file too). In Visual mode the selected lines are the
request, as you wrote them, comment markers and all: type
`# a function that reads two values and returns the sum`, select the line and
press `\w`, and the request is sent at once, with no float; the code replaces
those lines. `\w` asks a Claude Code of its own with the file alone and no
tool, on the model `write.model` (`'haiku'`, the cheapest), stopped after
`write.timeout_ms`; `\W` lets it read the project with the read-only tools
when that helps, on `write.deep_model` (`'sonnet'`; `'opus'` works too) at
`write.deep_effort` (`'high'`), stopped after `write.deep_timeout_ms`. Neither
may write anything. The code shows over the file as a fix does, with the
request named above it and a row naming its keys, which are its own: `\Wa`
accepts it as one undo step, writing no file, `\Wr` rejects it and leaves
your request as you wrote it, `\Wd` shows it as a diff (`\W` alone still
asks for code, after `'timeoutlen'`). `\WW` asks as `\W` does, but the code
may also change other places of the file, as an import at the top or a
variable outside the function, where the file's own conventions put them;
each change shows as a proposal of its own, `]w` and `[w` move between them,
`\Wa`, `\Wr` and `\Wd` act on the one under the cursor, and `\WA` accepts
all those left as one undo step, `\WR` rejects them. aineo refuses an answer that would change
any line outside the request, or the line under the cursor. A fix and written
code replace each other, and the same request on unchanged code shows the code
kept from before. `:Aineo write [deep]`, with a range for the request's lines,
does the same. The groups are `AineoWrite`, `AineoWriteGutter` and
`AineoWriteGutterFill`.

`\WT` writes tests and `\WI` the code a test asks for, with `write.model`
and the file alone, as `\w` does. In a source, `\WT` shows the test window,
the source's test file below it in the middle column, and lists the tests
worth writing for the code around the cursor in a checklist; those you choose
are written into the test file, wherever they belong, imports and helpers
included, each a proposal of its own decided as `\WW`'s are. In a test file,
`\WT` writes the test of a requirement, the selected lines or one typed in a
float, which is test-driven development's first step; `\WI` on that test
writes the code that makes it pass in its source, shown in the window above.
Where a source's test file is, `aineo.test_layout` tells; `\Wp` in the test
window corrects it and `\Wn` shows the next test file found. A test file or a
source not on disk is written, with its folders, at the path the test layout
gave, when you accept its first proposal, never over a file that is on disk
by then, and never if you reject them all. While any written code shows,
`\Ws` asks how to change it and asks again, its answer in place of the
proposals left.

An explanation shows as a band tinted from your colour scheme, its text italic
in the accent of `DiagnosticInfo`, starting at the explained line's indent,
with a `▎` and the label `expl` in the number column and the line's number in
the accent. The groups are `AineoExplain`, `AineoExplainGutter`,
`AineoExplainGutterFill` and `AineoExplainNr`, and `AineoExplainIssue`,
`AineoExplainIssueGutter`, `AineoExplainIssueGutterFill` and
`AineoExplainIssueNr` for issues, and `AineoExplainIssueMarked` and
`AineoExplainIssueMarkedGutter` for a marked issue; define one yourself and
aineo keeps it.

While a request runs, a badge in the top right corner of its window shows a
spinner, what it does and the seconds it has run, and the `┊` line above the
first line asked for spins too. Both go when the request ends, however it ends.

`]v` and `[v` jump to the next and the previous explanation or issue of the
buffer, of either kind, with a count and wrapping around at the ends; the
keys exist in a buffer while it shows any, and a key you mapped yourself is
never replaced. To send issues to your Claude Code, press `\vm` on the line
an issue is shown above (in Visual mode, on the selected lines) to mark it:
the issue shows a `✓` where `▎` is, in a stronger tint, and the badge in the
window's corner counts them, ` 2 issues marked · \s sends ` (naming your
`prefix`'s key). Then `\s` in
that window sends them at once to the session's Claude Code, leaving Input as
it is: the words of `explain.issues_prompt`, then one line for each marked
issue, `- <path>:<line>: <text>`, the path from the folder Claude Code runs in
(absolute for a file outside it, as in another worktree). The
marks are cleared once sent, and the issues stay shown; with nothing marked,
`\s` sends Input as ever.

Every answer that was shown is kept in memory. Asking again for the same kind,
tools and lines while their text is unchanged places the kept answer at once and
starts no request; `:Aineo explain [issues] [tools] new` asks again. Each
request is a model call, billed as your Claude Code usage is.

## Run your services

`\x` asks for a command, with shell-command completion, and runs it through
your `'shell'` in the folder Neovim started in, in a terminal of its own in the
panes column. Press `\x` again, with the cursor in the stack, for another
command: each new terminal joins the bottom of the stack, the windows share
the column's rows equally, and each winbar names the command and says
`running` or `exited {code}`. `\X` adds an interactive shell to the stack
instead, with no question.

Switching to another pane hides the stack and leaves the processes running;
`\x` shows them again, with their output. A process that ends keeps its window
until you close it. To stop one, press Ctrl-C in its terminal or run
`:bdelete!` on it. Each tab has a stack of its own.

When you quit, aineo asks once, naming the commands, before it stops them with
their children; a `:qa!` you type for that quit stops them without asking,
and any other quit asks. Closing a tab with `\Q` asks
the same about that tab's processes. Processes do not start again at the next
start. `:help aineo-run` has the details.

## What Claude tells aineo

aineo starts Claude Code with an MCP server of its own. Its tools `report` and
`announce_work` tell aineo what Claude does, `run`, `run_output` and
`run_stop` give Claude the run pane, and `test_layout` tells aineo where the
project keeps its tests, `walkthrough_plan` gives your walkthrough its pane
and `walkthrough_step` shows Claude's walkthrough of code, one step at a time.
`terminal_output`, `buffers` and `buffer_read` let Claude read a terminal you
share and the buffers you have open.
`report`, `announce_work`, `run_output`, `test_layout`, `walkthrough_plan`,
`walkthrough_step` and the three read tools are allowed without asking; `run`
and `run_stop` are not.

- **`report`.** Claude calls it to tell you what it does: a `task`, a `status`
  (`started`, `progress`, `blocked`, `done` or `failed`), a one-line `summary`
  and, optionally, `details`. Each report is a line in the Agent Report,
  `HH:MM [status] task — summary`, with its details as items below, under a
  separator line for its day (`── Today ──`, `── Yesterday ──`, `── Mon 19 Oct ──`).
  A report goes to the tab whose Claude sent it.
- **`announce_work`.** Every agent and subagent must call it once per
  worktree it works in, right after it creates the worktree or a branch in
  it, and again whenever the set of branches it works on there changes, and,
  before its first change in a repository other than the session's, for that
  checkout, with the branch checked out there and its current commit as base,
  with
  the absolute path of the `worktree` folder (a relative one is refused), a
  short `label` and `branches`, every branch it is
  working on there, each a `name` and the `base` commit it was created from.
  A call replaces that worktree's branches, so a branch left out leaves the
  list, and an empty `branches` takes the worktree out. A branch git does
  not have, or a base git cannot resolve in the worktree's folder nor in the
  session's repository, is refused, naming the item; the agent corrects it
  and calls again. It only informs aineo: the changes pane lists the
  worktree and its branches in its `Reported` section and shows that work
  as its focused view (see [The changes pane](#the-changes-pane)), and `s` lists it first.
  aineo's own `PostToolUse` hook catches the plain `git worktree add`,
  `git checkout -b`, `git switch -c` and `git branch <name>` commands
  Claude's `Bash` tool runs too, as a safety net: a branch made in a
  reported worktree joins that worktree's branches, and a worktree it sees
  added shows under `(no label)` until an agent's call labels it;
  `:help aineo-changes-hook` lists the forms.
- **`run`, `run_output` and `run_stop`.** Claude starts a command in the run
  pane with `run`, reads what a process printed with `run_output`, and stops
  it with `run_stop`. `run` and `run_stop` are for your explicit request only:
  Claude Code asks you for every call, even in its auto and bypass-permissions
  modes, and denies them in `dontAsk` mode. `run_output` needs no approval. It
  reads the output of a process you started with `\x` or Claude with `run`,
  never of the `\X` shells, and filters it by a Vim regex (`pattern`,
  `exclude`, `ignore_case`, `last`, `after_line`, `context`); the matching is
  stopped after 2 seconds. `:help aineo-run-tools` has the details.
- **`terminal_output`, `buffers` and `buffer_read`.** They only read: nothing
  is typed into a terminal and nothing runs. `terminal_output` reads the shell
  of the terminal pane or a `\X` shell of the tab, once you share it with `S`
  in Normal mode in that shell (or `:Aineo terminal share`), filtered as
  `run_output` filters (`terminal`, `pattern`, `ignore_case`, `last`,
  `after_line`); a terminal you have not shared is refused, and so is another
  tab's. Claude cannot watch a terminal: it reads when you ask it to, and
  follows what is new with `after_line`. `buffers` lists the buffers open in
  the editor, their kind and whether they have unsaved edits, aineo's own left
  out; `buffer_read` reads one by number or name, unsaved edits included, a
  range (`from`, `to`) or by a `pattern`, at most 400 lines and 32768 bytes
  an answer. `buffer_read` reads outside Claude Code's own `Read` permission
  rules: a `.env` you have open becomes readable. `mcp.read_buffers = false`
  turns `buffers` and `buffer_read` off. `:help aineo-terminal-share` has the
  details.
- **`test_layout`.** Claude calls it once per project, when it first learns
  how the project lays out its tests: a list of `rules`, each a preset by its
  id (`python.pytest.flat`, `js.jest.colocated`, `go.testing.colocated`,
  `java.junit.maven-mirror`, `c.ceedling.unity`, `lua.mini-test.flat`… for
  Python, JavaScript and TypeScript, Go, Java, C, C++ and Lua) or path
  templates of its own, such as
  `src/{path}/{name}.py` for the sources and `tests/{path}/test_{name}.py`
  for their tests. A template with a `..` or `.` folder, a `.git` folder in
  any letter case or a control character in it is refused, and so is a
  test file a rule gives through a link that leads out of the repository
  or to nothing; the worktree named must be of a repository the editor has
  open. The reply says how many of the project's sources each rule pairs with an
  existing test, and how many of those tests another rule pairs with a
  different source. Your own correction of a test file comes first, then
  Claude's rules, then the presets the repository shows (its `pytest.ini`,
  `go.mod`, `angular.json`…), then the language's default. aineo keeps them
  in its state folder, one file per repository, shared by its worktrees; the
  health check shows the rules in force. `:help aineo-test-layout` has the
  details.

- **`walkthrough_step`.** Ask Claude for a walkthrough of code, after an
  implementation, say: it plans one, tells you the plan is done and asks
  whether to start. Each step opens one file in the middle window and puts
  an explanation above up to 16 ranges of lines, in the look of `\v` under
  the label `walk`, with the heading `<step>/<total> · <title>` on the first,
  and marks the lines each range is about (a tint behind the row, the line
  number in the walkthrough's colour, the band's `▎` in the sign column), the
  cursor line, a selection, a search match and diagnostics staying in view
  over it;
  the window you are in is not moved, and while you type in the middle window
  the step waits until you stop typing. The agent moves only when you ask:
  `\vn` sends `Next walkthrough step`, `\vp` `Previous walkthrough step`
  and `\vq` `End the walkthrough`, which also clears the bands, to the Claude
  Code of your tab; while the agent works, or has not answered the last
  message, the next key waits (one at most, the last replacing it) and goes
  when its turn ends or a step is shown, or after 10 s if the agent is not
  seen working: it waits for the answer to the last, so no two are queued.
  `\vc` drops it. `\Vq` ends the walkthrough as `\vq` does and asks the agent,
  in its place, to write the whole walkthrough as a record, an HTML file and
  the PDF made from it, at `<Claude's folder>/<walkthrough.record_folder>/<date>-<slug>.pdf`:
  the walkthrough plan on the first page, then every step of the plan in full,
  those you did not reach too, each with its explanation and the code it marked; when that turn ends, aineo tells you
  whether the PDF is there (`:help aineo-walkthrough-record`). A switch of the tab's session ends the walkthrough. The file must lie in a repository the editor has open or in a
  worktree its agents reported, with the guards `test_layout` applies to its
  paths (nothing under `.git`, also by a link, no link out), be a regular file of at most
  1 MiB, and be checked out: a branch no worktree has checked out has no file
  to show. Claude is told to plan the way the solution is built, a concept
  introduced before any step that relies on it. `:help aineo-walkthrough` has
  the details.

- **`walkthrough_plan`.** Once you say yes to the plan of a walkthrough,
  Claude sends it before step 1: a title, a summary of what the walkthrough is
  about, the features and changes it covers, and its steps, each with its file
  and the concepts it introduces. The walkthrough pane shows it in the
  Report's place, as wide as the Report's window (wrapped again when you
  resize), with `✓` before the steps shown, `▸` and a tint on the one on show,
  each file under its step and the concepts with the step that introduces
  them. Enter on a step, its file or a concept asks Claude to go to that step,
  as `Go to walkthrough step N`, waiting for the agent's turn as `\vn` does.
  The pane shows itself when the plan arrives and gives the Report back when
  the walkthrough ends; `\pw` brings it back. `:help aineo-walkthrough-pane`
  has the details.

aineo also gives Claude Code hooks that tell aineo when you switch session
inside Claude Code with `/clear`, `/resume` or `/branch`, so the Report,
Input's draft and the changes pane follow the session Claude Code is on.

aineo starts each tab's Claude Code with Claude Code's agent view turned off
(`"disableAgentView": true`, added to the settings aineo gives it, yours
kept). In an aineo tab there is no agent view and no `/background`, and
`/fork` runs a forked subagent. `/resume` of a conversation that runs in the
background only prints how to attach to it: open it with `\S`, which
attaches a new tab to it, or with `claude attach <id>` outside aineo.
`:help aineo-agent-view` has the details.

## Settings

aineo reads `vim.g.aineo`, a table set before it loads, or the options
passed to `require('aineo').setup()`, which win over `vim.g.aineo`. A wrong
value is reported once, naming the setting; at startup it also means no
keys and no autostart.

```lua
vim.g.aineo = {
  prefix = '\\',
  terminal_prefix = '<C-\\>',
  autostart = true,
  claude = {
    cmd = { 'claude' },
    hide_multiplexer = true,
  },
  layout = {
    report_height = 2 / 3,
    claude_side = 'left',
    orientation = 'auto',
    explorer_column = 'right',
    explorer_width = 1 / 4,
    file_beside_explorer = true,
    panel_numbers = false,
    claude_redraw_on_resize = true,
  },
  changes = {
    -- working_branch = 'origin/dev',
    graph_limit = 1000,
  },
  tabs = { padding = 2, always_show = true },
  find = { picker = 'auto' },
  walkthrough = { record_folder = 'walkthroughs' },
  explorer = {
    guides = true,
    icons = true,
    dim = true,
    counts = true,
    compact = true,
    diagnostics = true,
  },
  explain = {
    model = 'sonnet',
    timeout_ms = 180000,
    deep_model = 'sonnet',
    deep_effort = 'high',
    deep_timeout_ms = 300000,
    fix_model = 'sonnet',
    fix_effort = 'high',
    fix_timeout_ms = 300000,
    issues_prompt = 'Some issues were found in this code, can you check and propose a fix if the issue holds:',
  },
  write = {
    model = 'haiku',
    timeout_ms = 120000,
    deep_model = 'sonnet',
    deep_effort = 'high',
    deep_timeout_ms = 300000,
  },
  office = {
    idle_ms = 180000,
    pack = 'default',
    pieces = {},
    commands = {
      tests = { 'make test', 'make test_file', 'npm test', 'pytest', 'go test', 'cargo test', 'busted', 'mix test', 'rspec' },
      committing = { 'git commit', 'git push', 'gh pr create' },
      searching = { 'rg', 'grep', 'git grep', 'find', 'fd', 'ag', 'ack' },
      reading = { 'cat', 'head', 'tail', 'less', 'bat', 'sed -n' },
    },
  },
  mcp = {
    read_buffers = true,
  },
}
```

| Setting | Default | Does |
|---|---|---|
| `prefix` | `'\'` | The key sequence before each of aineo's Normal-mode keys. `false` maps no key; `:Aineo` and the `<Plug>` mappings remain. |
| `terminal_prefix` | `'<C-\>'` | The same for Terminal and Insert mode. `false` maps none. |
| `autostart` | `true` | Whether a bare `nvim` opens the layout by itself. |
| `claude.cmd` | `{ 'claude' }` | The command run in Claude Code's terminal, a list of words, never through a shell. It must not hold `--continue`, `--resume` or `--session-id`: aineo picks the session. |
| `claude.hide_multiplexer` | `true` | Whether Claude Code starts without the variables that tell it a terminal multiplexer runs it (see below). |
| `layout.report_height` | `2/3` | The Report's share of the panes column, a number strictly between 0 and 1. |
| `layout.claude_side` | `'left'` | The side of the screen Claude Code's terminal is on, `'left'` or `'right'`; the panes column is on the other side and the file column between. |
| `layout.orientation` | `'auto'` | How the layout lies: `'horizontal'` in columns side by side, `'vertical'` in bands stacked from top to bottom, and `'auto'` in bands while the screen is taller than wide (fewer columns than twice its lines) and in columns otherwise, turning as the editor is resized. `:Aineo layout vertical`, `horizontal` and `auto` switch every tab live. |
| `layout.explorer_column` | `'right'` | Where the explorer column is: `'left'` or `'right'` keeps the explorer always visible as a column the full height of the screen at that side, beside the other three, and `\e` moves into it; `false` keeps the explorer a pane that `\e` shows. A call to `setup()` applies it at once in every tab. |
| `layout.explorer_width` | `1 / 4` | The explorer column's width: a number strictly between 0 and 1 is that share of the screen's width, rounded down to whole columns but never fewer than 40, and follows the screen as it is resized; a whole number of at least 1 is that many columns, as is. It does nothing while `layout.explorer_column` is `false`. |
| `layout.file_beside_explorer` | `true` | Where the file column opens while the explorer column is shown and the file was picked in neither the explorer nor a pane of the panes column (Input's prompt is none), such as with `\f`: beside the explorer column (on its right when the explorer column is at the left edge, on its left when at the right edge), or, with `false`, between Claude Code and the panes column. A file picked in the explorer opens beside it and one picked in the panes column between Claude Code and the panes column, whatever this says; an open file column moves to the place of the panel a file is picked in next. `\E` and a live `setup()` that changes this option move an open file column to where it belongs. |
| `layout.panel_numbers` | `false` | Whether the panels, the windows of the layout that show no file (Claude Code, the Report, Input, the explorer, the changes, terminal, run and walkthrough panes), show your line numbers, sign column, fold column and status column. With `false` they show none, only the separator between windows, whatever your global settings say, and files keep yours; `true` starts with them shown. `\tn` toggles it live in every tab. |
| `layout.claude_redraw_on_resize` | `true` | Whether aineo sends Claude Code one Ctrl+L after telling it the final size of its window, which makes it redraw its whole screen at that size, so that text it wrote while the window was narrower is laid out again; one for each run of resizes, none while a window is zoomed fully. `false` sends none, for a Claude Code whose Ctrl+L does something else; it still gets its size. |
| `changes.working_branch` | none | The branch work lands in, as git reads a name, such as `origin/dev`. Unset, it is the default branch of the remote `origin`. With none set and no `origin/HEAD`, the changes pane shows no Landed section. aineo never fetches. |
| `changes.graph_limit` | `1000` | How many commits the commit graph (`t` in the commits window) draws, newest first, a whole number of at least 1. The graph says when older ones are not shown. |
| `tabs.padding` | `2` | Spaces either side of each title in aineo's tab line, from 0 to 8. |
| `tabs.always_show` | `true` | Whether the tab line shows with a single tab page: aineo sets `'showtabline'` to `2` once, when its first tab opens, and a value you set afterwards is kept. `false` leaves `'showtabline'` as you have it. Read at the first tab: a later change needs a restart. |
| `find.picker` | `'auto'` | The picker `\f` hands its search to: `'auto'` takes the first installed of snacks.nvim, fzf-lua, telescope.nvim and mini.pick; `'snacks'`, `'fzf-lua'`, `'telescope'` or `'mini.pick'` takes that one alone. With none installed, or the one named missing, aineo lists the files through `vim.ui.select()`. None is a dependency. |
| `walkthrough.record_folder` | `'walkthroughs'` | The folder `\Vq` has the walkthrough's record written in: under the folder Claude Code started in when relative, as it is when absolute. |
| `explorer.guides` | `true` | Whether the explorer lays guides over the indent of its entries. |
| `explorer.icons` | `true` | Whether the explorer shows file icons from mini.icons or nvim-web-devicons, when either is installed. |
| `explorer.dim` | `true` | Whether unchanged files dim while a changed file shows. |
| `explorer.counts` | `true` | Whether folders show the number of changed files below them and changed files the lines added and removed; `false` also stops the `git diff --numstat` that reads them. |
| `explorer.compact` | `true` | Whether a chain of folders each holding a folder alone shows on one line. |
| `explorer.diagnostics` | `true` | Whether files show their errors and warnings. |
| `explorer.numbers` | `false` | The old name of `layout.panel_numbers`: `true` here does what `true` there does. |
| `explain.model` | `'sonnet'` | The model of the Claude Code that `\v` and `\V` start to explain code, as `claude --model` takes it: an alias such as `'opus'` or a full name. A non-empty string. |
| `explain.timeout_ms` | `180000` | How long a request to explain code may run before aineo stops its Claude Code, a whole number of milliseconds of at least 1. |
| `explain.deep_model` | `'sonnet'` | The model of the Claude Code that `\VV` and `\VVI` start, as `claude --model` takes it. A non-empty string. |
| `explain.deep_effort` | `'high'` | The effort of that Claude Code, as `claude --effort` takes it: `'low'`, `'medium'`, `'high'`, `'xhigh'` or `'max'`. |
| `explain.deep_timeout_ms` | `300000` | How long a deep request may run before aineo stops its Claude Code, a whole number of milliseconds of at least 1. |
| `explain.fix_model` | `'sonnet'` | The model of the Claude Code that `\Vf` and `\VVf` start, as `claude --model` takes it. A non-empty string. |
| `explain.fix_effort` | `'high'` | The effort of that Claude Code, as `claude --effort` takes it: `'low'`, `'medium'`, `'high'`, `'xhigh'` or `'max'`. |
| `explain.fix_timeout_ms` | `300000` | How long a request for a fix may run before aineo stops its Claude Code, a whole number of milliseconds of at least 1. |
| `explain.issues_prompt` | `'Some issues were found in this code, can you check and propose a fix if the issue holds:'` | The words that open the message `\s` sends when issues are marked, before the line for each issue. A non-empty string. |
| `write.model` | `'haiku'` | The model of the Claude Code that `\w` starts to write code, as `claude --model` takes it. A non-empty string. |
| `write.timeout_ms` | `120000` | How long a request of `\w` may run before aineo stops its Claude Code, a whole number of milliseconds of at least 1. |
| `write.deep_model` | `'sonnet'` | The model of the Claude Code that `\W` starts, as `claude --model` takes it, such as `'opus'`. A non-empty string. |
| `write.deep_effort` | `'high'` | The effort of that Claude Code, as `claude --effort` takes it: `'low'`, `'medium'`, `'high'`, `'xhigh'` or `'max'`. `\w` passes none. |
| `write.deep_timeout_ms` | `300000` | How long a request of `\W` may run before aineo stops its Claude Code, a whole number of milliseconds of at least 1. |
| `office.idle_ms` | `180000` | How long the cursor stays out of the panes column before the office shows by itself, in milliseconds, a whole number of at least 1; `false` turns that off, and the office then shows only for `\O`. It needs `'termguicolors'`. See `:help aineo-config-office.idle_ms`. |
| `office.pack` | `'default'` | The pack the office draws: a name of letters, digits, `_` and `-`, or a list of names, one picked at random each time the office shows. `'default'` and `'space_station'` ship with aineo-office; others are found on `'runtimepath'` under `aineo-office/<name>/`. A pack that cannot be used gives way to the default, with a warning. `:Aineo office pack <name>` replaces it for this Neovim. See `:help aineo-config-office.pack`. |
| `office.pieces` | `{}` | Art files of your own that replace pieces of the pack, by piece name: `{ desk = '~/art/desk.txt' }`. A file with a problem is left out, with a warning. See `:help aineo-config-office.pieces`. |
| `office.commands` | the four lists in the example above | How the office tells what a shell command does: `tests`, `committing`, `searching` and `reading`, each a list of matches. A match is plain words (`'make test'`, whole words), a glob (`'cat *.md'`) or `{ lua_pattern = '^make%s+test' }`, a Lua pattern that may repeat (`*`, `+`, `-`) once at most. Heredoc bodies are not read. A command is split at `&&`, `\|\|`, `;` and `\|`, and the first class any part matches names it. A class left out has no match. See `:help aineo-config-office.commands`. |
| `mcp.read_buffers` | `true` | Whether Claude may list and read the buffers you have open with `buffers` and `buffer_read`, outside Claude Code's own `Read` permission rules; `false` turns both off. `terminal_output` reads what you share either way. See `:help aineo-config-mcp.read_buffers`. |

The `office` settings are the office's, read when aineo-office is installed
(see [The office](#the-office)); without it, aineo takes them unchecked and nothing reads
them.

The highlight groups can be overridden in a colorscheme or with
`:highlight`. The tab line uses `AineoTabLineSel`, `AineoTabLine` and
`AineoTabLineFill`. The Report uses `AineoReportTime`,
`AineoReportStarted`, `AineoReportProgress`, `AineoReportBlocked`,
`AineoReportDone`, `AineoReportFailed`, `AineoReportStatusBold`,
`AineoReportLink`, `AineoReportPath` and `AineoReportDay`. The changes pane uses the
`AineoChanges*` groups. `:help aineo` lists each with its default.

## The activity indicator and tmux

When 'tabline' is empty, aineo draws a tab line of its own, and, with
`tabs.always_show` (on by default), has it show with a single tab page too.
An aineo tab's title ends with an indicator of what its Claude Code
is doing: `◒` and `◓` in turn while it works or a subagent of its runs, `●`
once it has stopped while you were in another tab, until you enter that
tab, and nothing otherwise.
`require('aineo').tab_title(n)` gives the title for a tab line of your own.

The indicator reads the title Claude Code sets on its terminal. Under tmux,
screen or zellij, Claude Code 2.1.301 keeps that title still, so no tab would
show activity. By default, `claude.hide_multiplexer = true`, aineo starts Claude
Code without `TMUX`, `TMUX_PANE`, `STY` and `ZELLIJ`, and the indicator works
inside a multiplexer.

What this costs: Claude Code inside aineo does not know it runs inside a
multiplexer, so its features that depend on knowing, such as agent teams
opening panes in tmux, are off there. Only Claude Code's environment changes;
the shell terminal and every other job keep the editor's.

To keep those features, set `claude = { hide_multiplexer = false }`. Claude
Code then gets the editor's environment as it is, no tab shows activity inside
a multiplexer, and, when Neovim runs inside one, `:checkhealth aineo` warns.
Under tmux, a mouse selection copied in Claude's window then prints
`52;c;<base64>` there (the copy, base64-encoded).
The indicator also does not work when `CLAUDE_CODE_DISABLE_TERMINAL_TITLE` is
set to `1`, `true`, `yes` or `on`. It reads the title of Claude Code 2.1.301
from that version's program; it has not been seen in a real turn, and a later
version may change the title.

## Health check

`:checkhealth aineo` reports the Neovim version, the configuration (an unknown
key is named), whether `claude` runs, whether its agent view is off in aineo's
tabs, the shell, the server socket, the prefix
mappings, the tab line, the activity indicator, the picker `\f` uses, how code
is explained and written, the office (whether aineo-office is installed and,
when it is, its packs found) and why the autostart did or
did not run.
It starts no Claude session and opens no layout; the one command it runs is
`claude.cmd` with `--version` appended.

## Development

From a clone, with `stylua` and `selene` installed:

```
make deps        # fetches mini.nvim at its pinned commit
make test        # runs the suite under mini.test, with a fake claude
make lint        # stylua --check and selene
make format      # stylua in place
```

The real Claude Code never runs in the suite.

The project's knowledge vault is a repository of its own. To read or write
it, clone it into the git-ignored `knowledge-vault/` at the checkout's root:

```
git clone https://github.com/mathiasbrito/aineo-knowledge.git knowledge-vault
```

## License

MIT. See [LICENSE](LICENSE).
