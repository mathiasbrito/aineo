--- aineo's composition root, sourced by Neovim at every startup: `:Aineo`, the
--- `<Plug>(aineo-…)` mappings, and, once the editor has started, the prefix
--- mappings, their twins in Terminal and Insert mode, and the autostart. It
--- stays cheap: sourcing it requires no aineo module; once the editor has
--- started it loads the configuration, to read the prefixes and `autostart`,
--- and the table of keys (`aineo.keys`, which loads nothing), to map them,
--- and the other homes load when a command, a mapping or the autostart first
--- needs them. `aineo.entry`, the body of this composition
--- root, loads with the first command or mapping, and at startup only to
--- tell the user an error (a wrong setting), when a session plugin has
--- restored a session, or when the autostart is about to open the layout,
--- to check the office's settings (which finds the office).
---
--- The prefixes are mapped, and the autostart decided, from the configuration
--- as it stands when the editor has started (`VimEnter`) — after the user's
--- init, and so after a plugin manager has run `setup()`. When this file is
--- sourced later, the prefixes are mapped in the first scheduled callback
--- after it, once the plugin manager that sourced it has run `setup()` in the
--- same tick, as lazy.nvim does, and nothing starts by itself.
---
--- What the autostart decided, and why, is recorded in the editor variable
--- `vim.g.aineo_startup` for `:checkhealth aineo` to report.
---
--- What each command and mapping does — the tabs of aineo and their actions —
--- is the body of this composition root, `aineo.entry`, which a callback
--- requires when it first runs; this file holds the registrations and the
--- keys.
---
--- It runs once. Setting `vim.g.loaded_aineo` before startup turns it off, and
--- sourcing it again does nothing.

if vim.g.loaded_aineo then
  return
end
vim.g.loaded_aineo = true

--- `:Aineo`'s subcommands, in the order it offers them.
local SUBCOMMANDS = {
  'send',
  'open',
  'report',
  'input',
  'claude',
  'claude-numbers',
  'panel-numbers',
  'sessions',
  'new',
  'pane',
  'explorer',
  'run',
  'claim',
  'tab',
  'diff',
  'find',
  'zoom',
  'focus',
  'terminal',
  'layout',
  'explain',
  'write',
  'office',
  'cheatsheet',
}

--- The words `:Aineo explain` takes, in the order it offers them: `tools`
--- lets Claude Code read the project with read-only tools, `issues` asks it
--- for potential issues instead of explanations, `new` asks again whatever
--- answer is kept, and `clear` cleans the buffer back to how it behaved
--- when it was opened, as `\vc` does (`aineo.entry`'s
--- `clear_explanations()`). `issues`, `tools` and `new` are written in that
--- order, each at most once.
local EXPLAIN_WORDS = { 'tools', 'issues', 'new', 'clear' }

--- The words `:Aineo explain` offers after `words`, the words typed after
--- `explain`: every word after none, and after `issues` and `tools` the
--- words that may still follow them in that order, `new` last.
---
---@param words string[]
---@return string[]
local function explain_words_after(words)
  if #words == 0 then
    return EXPLAIN_WORDS
  end
  local after_issues = words[1] == 'issues' and vim.list_slice(words, 2) or words
  if words[1] ~= 'issues' and words[1] ~= 'tools' then
    return {}
  end
  if #after_issues == 0 then
    return { 'tools', 'new' }
  end
  if after_issues[1] == 'tools' and #after_issues == 1 then
    return { 'new' }
  end
  return {}
end

--- The words each subcommand that takes one is followed by, in the order
--- `:Aineo` offers them: `pane` takes the pane to show, `run` takes `shell`,
--- and `tab` takes `new`, `close` or the number of a tab page to move to; only
--- the numbers 1 to 9 have a `<Plug>` mapping, and `:Aineo tab` takes any
--- number (`aineo.entry`'s `jump_to_tab()`); `diff` takes `close`, and `zoom`
--- takes `full` (`ACTS_WITHOUT_A_WORD`), `layout` takes the side to put
--- Claude Code on, `swap` or `mirror`, or how the layout lies, `explorer` takes
--- `column`, `terminal` takes `share` or `unshare`, `explain` takes
--- `EXPLAIN_WORDS`,
--- and `write` takes `deep`, which lets Claude Code read the project.
local SUBCOMMAND_WORDS = {
  pane = { 'agent', 'changes', 'terminal', 'run', 'explorer', 'walkthrough' },
  explorer = { 'column' },
  run = { 'shell' },
  tab = { 'new', 'close', '1', '2', '3', '4', '5', '6', '7', '8', '9' },
  diff = { 'close' },
  zoom = { 'full' },
  layout = { 'swap', 'left', 'right', 'mirror', 'vertical', 'horizontal', 'auto' },
  terminal = { 'share', 'unshare' },
  explain = EXPLAIN_WORDS,
  write = { 'deep' },
}

--- The subcommands that take a range: `explain`, the lines whose code it
--- explains, and `write`, the lines that hold the request code is written
--- for; the others refuse one (`:Aineo` callback). They are no actions of
--- `ACTION_ARGUMENTS`: each has its own branch, and its own `<Plug>`
--- mappings.
local RANGE_SUBCOMMANDS = { explain = true, write = true }

--- The subcommands that take words (`SUBCOMMAND_WORDS`) and run an action
--- without one too: `:Aineo zoom` zooms the right column's window, and
--- `:Aineo zoom full` the window of the whole tab page.
local ACTS_WITHOUT_A_WORD = { zoom = true }

--- What `:Aineo` tells the user when it is not given one of its subcommands.
local USAGE = 'aineo: :Aineo takes one of ' .. table.concat(SUBCOMMANDS, ', ')

--- What `:Aineo claim` tells the user when it is given more than one word.
local CLAIM_USAGE = 'aineo: :Aineo claim takes at most one Claude session id'

--- What `:Aineo office` tells the user when it is given a word, or words,
--- that it does not take.
local OFFICE_USAGE =
  'aineo: :Aineo office takes check, states, preview, new, pack or reset, and the name of a pack'

--- The words `:Aineo office` takes, in the order it offers them, and the
--- function of `aineo.entry` that does what each says; `new` needs the name
--- of the pack to make, `reset` takes none, and the others take the name of a
--- pack, or none.
local OFFICE_WORDS = {
  { word = 'check', action = 'check_office_pack' },
  { word = 'states', action = 'show_office_states' },
  { word = 'preview', action = 'preview_office' },
  { word = 'new', action = 'start_office_pack', needs_a_name = true },
  { word = 'pack', action = 'choose_office_pack' },
  { word = 'reset', action = 'reset_office', takes_no_name = true },
}

--- The function of `aineo.entry` that does what `:Aineo` with `words` says,
--- when `words` are `office`, one of `OFFICE_WORDS` and a pack's name (or none,
--- unless the word needs one); `nil` otherwise.
---
---@param words string[]
---@return string|nil action
local function office_action_of(words)
  if words[1] ~= 'office' then
    return nil
  end
  local names_given = #words - 2
  for _, office_word in ipairs(OFFICE_WORDS) do
    local takes_the_names = (names_given == 1 and not office_word.takes_no_name)
      or (names_given == 0 and not office_word.needs_a_name)
    if words[2] == office_word.word and takes_the_names then
      return office_word.action
    end
  end
end

--- What `:Aineo tab` tells the user when it is given no word, another word
--- than `new` or `close`, or more than one.
local TAB_USAGE = 'aineo: :Aineo tab takes new, close, or the number of a tab to move to'

--- What `:Aineo` tells the user when `words`, its arguments, run no action:
--- for `claim`, that it takes at most one word; for `tab`, what it takes
--- (`TAB_USAGE`); for a subcommand that takes words (`SUBCOMMAND_WORDS`),
--- which ones it takes; and `USAGE` otherwise.
---
---@param words string[]
---@return string
local function usage(words)
  if words[1] == 'claim' then
    return CLAIM_USAGE
  end
  if words[1] == 'tab' then
    return TAB_USAGE
  end
  if words[1] == 'office' then
    return OFFICE_USAGE
  end
  local subcommand_words = SUBCOMMAND_WORDS[words[1]]
  if not subcommand_words then
    return USAGE
  end
  return ('aineo: :Aineo %s takes one of %s'):format(words[1], table.concat(subcommand_words, ', '))
end

--- `:Aineo`'s arguments that each run an action, in `SUBCOMMANDS`' order,
--- `RANGE_SUBCOMMANDS` left out:
--- each subcommand alone, or followed by each of its words
--- (`SUBCOMMAND_WORDS`), as `pane agent`; a subcommand that runs without a
--- word too (`ACTS_WITHOUT_A_WORD`) has both. Built with plain loops, so that
--- sourcing this file loads no module Neovim has not loaded (`vim.iter`).
local ACTION_ARGUMENTS = {}
for _, subcommand in ipairs(SUBCOMMANDS) do
  local words = SUBCOMMAND_WORDS[subcommand]
  if not RANGE_SUBCOMMANDS[subcommand] then
    if not words or ACTS_WITHOUT_A_WORD[subcommand] then
      table.insert(ACTION_ARGUMENTS, subcommand)
    end
    for _, word in ipairs(words or {}) do
      table.insert(ACTION_ARGUMENTS, subcommand .. ' ' .. word)
    end
  end
end

--- The words `:Aineo tab` offers: `new`, `close`, and the number of each tab
--- page that exists.
---
---@return string[]
local function tab_words()
  local words = { 'new', 'close' }
  for number = 1, #vim.api.nvim_list_tabpages() do
    table.insert(words, tostring(number))
  end
  return words
end

--- The words `:Aineo` offers after `typed`, the words before the one the
--- cursor is in, the command's name first: its subcommands after the name
--- alone, the words of a subcommand that takes them (`SUBCOMMAND_WORDS`)
--- after that subcommand, the words `explain` may be followed by
--- (`explain_words_after()`), the running sessions of this Neovim's
--- directory after `claim` (`aineo.entry`'s `running_sessions_here()`),
--- `new`, `close` and the numbers of the tab pages after `tab`
--- (`tab_words()`), and nothing otherwise.
---
---@param typed string[]
---@return string[]
local function offered_words(typed)
  if #typed == 1 then
    return SUBCOMMANDS
  end
  if #typed == 2 and typed[2] == 'claim' then
    return require('aineo.entry').running_sessions_here()
  end
  if #typed == 2 and typed[2] == 'tab' then
    return tab_words()
  end
  if #typed == 2 and typed[2] == 'office' then
    return vim.tbl_map(function(office_word)
      return office_word.word
    end, OFFICE_WORDS)
  end
  if
    #typed == 3
    and typed[2] == 'office'
    and vim.tbl_contains({ 'check', 'states', 'preview', 'pack' }, typed[3])
  then
    return require('aineo.entry').office_pack_names()
  end
  if #typed == 2 and typed[2] ~= 'explain' then
    return SUBCOMMAND_WORDS[typed[2]] or {}
  end
  if typed[2] == 'explain' then
    return explain_words_after(vim.list_slice(typed, 3))
  end
  return {}
end

--- Whether `word`, a word of the command line, is `:Aineo`'s name, whole or
--- shortened (`:Ain`), after any range written before it (`5Aineo`).
---
---@param word string
---@return boolean
local function names_the_command(word)
  local name = word:match('(A%a*)$')
  return name ~= nil and vim.startswith('Aineo', name)
end

--- The words of `typed` from the last word that names `:Aineo`
--- (`names_the_command()`) on: what comes before the last `:Aineo` on the
--- line — command modifiers, such as `:silent` or `:vertical`, a range, such
--- as a mark (`'A`), or commands before a bar — left out.
---
---@param typed string[]
---@return string[]
local function words_from_the_name(typed)
  for index = #typed, 1, -1 do
    if names_the_command(typed[index]) then
      return vim.list_slice(typed, index)
    end
  end
  return typed
end

--- What `:Aineo` completes the word the cursor is in to: the words it offers
--- there (`offered_words()`) that begin with `argument_lead`, what the user
--- has typed of that word. The words before it are read from `command_line`
--- up to `cursor_position`, from the last word that names the command on
--- (`words_from_the_name()`), so that a command modifier, a range or a
--- command and a bar before the name change nothing.
---
---@param argument_lead string
---@param command_line string
---@param cursor_position integer
---@return string[]
local function complete_subcommand(argument_lead, command_line, cursor_position)
  local before = command_line:sub(1, cursor_position - #argument_lead)
  local typed = words_from_the_name(vim.split(before, '%s+', { trimempty = true }))
  return vim.tbl_filter(function(word)
    return vim.startswith(word, argument_lead)
  end, offered_words(typed))
end

--- aineo's configuration, resolved from `vim.g.aineo` and the options
--- `require('aineo').setup()` recorded (`aineo.config`'s `resolve_config()`).
--- Raises its error naming the setting that is wrong.
---
---@return table
local function resolved_config()
  local config = require('aineo.config')
  return (config.resolve_config(vim.g.aineo, config.recorded_setup_options()))
end

--- Runs `action`, and tells the user once, with one error notification, the
--- error it raises (`aineo.entry`'s `tell_error()`, which loads that home only
--- then). Returns whether `action` ran without an error and, when it did not,
--- the line the user was told.
---
---@param action fun()
---@return boolean succeeded
---@return string|nil failure
local function run(action)
  local succeeded, failure = pcall(action)
  if succeeded then
    return true
  end
  return false, require('aineo.entry').tell_error(failure)
end

--- Does what `:Aineo` does with `argument`, one of `ACTION_ARGUMENTS`
--- (`aineo.entry`'s `act()`), and tells the user once the error it raises
--- (`run()`). Returns what `run()` returns.
---
---@param argument string
---@return boolean succeeded
---@return string|nil failure
local function run_action(argument)
  return run(function()
    require('aineo.entry').act(argument)
  end)
end

--- The `<Plug>` mapping that does what `:Aineo` with the argument
--- `argument` does, its words joined by `-`: `<Plug>(aineo-pane-agent)` for
--- `pane agent`.
---
---@param argument string
---@return string
local function plug_mapping(argument)
  return ('<Plug>(aineo-%s)'):format((argument:gsub(' ', '-')))
end

for _, argument in ipairs(ACTION_ARGUMENTS) do
  vim.keymap.set('n', plug_mapping(argument), function()
    run_action(argument)
  end, { desc = 'aineo: ' .. argument })
end

--- What each action that has a Visual-mode form does in Visual mode, by its
--- argument in `ACTION_ARGUMENTS`: Send sends the selection alone, in the
--- tab the selection is in (`aineo.entry`'s `send_visual_selection()`).
---@type table<string, fun()>
local VISUAL_ACTIONS = {
  send = function()
    require('aineo.entry').send_visual_selection()
  end,
}

for argument, action in pairs(VISUAL_ACTIONS) do
  vim.keymap.set('x', plug_mapping(argument), function()
    run(action)
  end, { desc = 'aineo: ' .. argument .. ' the selection' })
end

--- The `<Plug>` mapping of `S` in a shell terminal of aineo's: shares the
--- current terminal with Claude, or stops sharing it (`aineo.entry`'s
--- `toggle_terminal_sharing()`); `:Aineo terminal share` and `:Aineo
--- terminal unshare` do each half.
vim.keymap.set('n', '<Plug>(aineo-terminal-share-toggle)', function()
  run(function()
    require('aineo.entry').toggle_terminal_sharing()
  end)
end, { desc = 'aineo: share this terminal with Claude, or stop sharing it' })

--- What explaining code asks for, by the words of its `<Plug>` mappings
--- after `aineo-`, in Normal mode and in Visual mode: explanations or
--- potential issues, from the code alone or with read-only tools, or as a
--- deep request whose prompt the user edits first (`aineo.entry`'s
--- `explain()`).
local EXPLAIN_ORDERS = {
  explain = { tools = false },
  ['explain-tools'] = { tools = true },
  ['explain-issues'] = { tools = false, kind = 'issues' },
  ['explain-issues-tools'] = { tools = true, kind = 'issues' },
  ['explain-deep'] = { tools = true, deep = true },
  ['explain-deep-issues'] = { tools = true, kind = 'issues', deep = true },
}

for words, order in pairs(EXPLAIN_ORDERS) do
  vim.keymap.set('n', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry').explain(order)
    end)
  end, { desc = 'aineo: ' .. words })
  vim.keymap.set('x', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry').explain_selection(order)
    end)
  end, { desc = 'aineo: ' .. words .. ' the selected lines' })
end

--- The `<Plug>` mapping that marks the issues on the cursor's line, or on
--- the selected lines in Visual mode, or unmarks those marked
--- (`aineo.entry`'s `mark_issues()` and `mark_issues_selection()`).
vim.keymap.set('n', '<Plug>(aineo-explain-mark)', function()
  run(function()
    require('aineo.entry').mark_issues()
  end)
end, { desc = 'aineo: mark the issues on this line' })
vim.keymap.set('x', '<Plug>(aineo-explain-mark)', function()
  run(function()
    require('aineo.entry').mark_issues_selection()
  end)
end, { desc = 'aineo: mark the issues on the selected lines' })

--- What asking a fix asks for, by the words of its `<Plug>` mappings after
--- `aineo-`, in Normal mode: a fix of the issue on the cursor's line, its
--- prompt edited first or not (`aineo.entry`'s `propose_fix()`).
local FIX_ORDERS = {
  ['explain-fix'] = { steered = false },
  ['explain-fix-steered'] = { steered = true },
}

for words, order in pairs(FIX_ORDERS) do
  vim.keymap.set('n', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry').propose_fix(order)
    end)
  end, { desc = 'aineo: ' .. words })
end

--- What writing code asks for, by the words of its `<Plug>` mappings after
--- `aineo-`, in Normal mode, for a request typed in a float, the code below
--- the cursor's line, and in Visual mode, for the request the selected lines
--- hold: from the file alone or reading the project, and, reading the
--- project, code that may edit the whole file (`aineo.entry`'s `write()`
--- and `write_selection()`).
local WRITE_ORDERS = {
  write = { deep = false },
  ['write-deep'] = { deep = true },
  ['write-file'] = { deep = true, whole_file = true },
}

for words, order in pairs(WRITE_ORDERS) do
  vim.keymap.set('n', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry').write(order)
    end)
  end, { desc = 'aineo: ' .. words })
  vim.keymap.set('x', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry').write_selection(order)
    end)
  end, { desc = 'aineo: ' .. words .. ' for the selected lines' })
end

--- What writing tests and code from a test ask for, by the words of their
--- `<Plug>` mappings after `aineo-`: in Normal mode for the code or the
--- test around the cursor, in Visual mode for the selected lines
--- (`aineo.entry`'s `write_tests()`, `write_implementation()` and their
--- `_selection()` twins).
local TEST_ORDERS = {
  ['write-tests'] = 'write_tests',
  ['write-implementation'] = 'write_implementation',
}

for words, action in pairs(TEST_ORDERS) do
  vim.keymap.set('n', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry')[action]()
    end)
  end, { desc = 'aineo: ' .. words })
  vim.keymap.set('x', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry')[action .. '_selection']()
    end)
  end, { desc = 'aineo: ' .. words .. ' for the selected lines' })
end

--- The `<Plug>` mappings of the test window and of refining written code,
--- by the words after `aineo-`, in Normal mode: show or hide the test
--- window, correct the path of its test file, show the next one found
--- (`aineo.entry`'s `toggle_test_window()`, `correct_test_file()`,
--- `next_test_file()`), and refine the written code shown
--- (`refine_written()`).
local TEST_WINDOW_ACTIONS = {
  ['test-window'] = 'toggle_test_window',
  ['test-path'] = 'correct_test_file',
  ['test-next'] = 'next_test_file',
  ['write-steer'] = 'refine_written',
}

for words, action in pairs(TEST_WINDOW_ACTIONS) do
  vim.keymap.set('n', ('<Plug>(aineo-%s)'):format(words), function()
    run(function()
      require('aineo.entry')[action]()
    end)
  end, { desc = 'aineo: ' .. words })
end

--- The `<Plug>` mapping that returns the current buffer to how it behaved
--- when it was opened, as `:Aineo explain clear` does (`aineo.entry`'s
--- `clear_explanations()`).
vim.keymap.set('n', '<Plug>(aineo-explain-clean)', function()
  run(function()
    require('aineo.entry').clear_explanations()
  end)
end, { desc = 'aineo: clean the explanations from this buffer' })

--- What each key of a walkthrough asks of the agent, by the words of its
--- `<Plug>` mappings after `aineo-walk-`: the next step, the previous step,
--- or the end (`aineo.entry`'s `walk()`).
for _, move in ipairs({ 'next', 'previous', 'end' }) do
  vim.keymap.set('n', ('<Plug>(aineo-walk-%s)'):format(move), function()
    run(function()
      require('aineo.entry').walk(move)
    end)
  end, { desc = 'aineo: ask the agent for the walkthrough move ' .. move })
end

--- The `<Plug>` mapping that ends the walkthrough and asks the agent for its
--- record as a PDF (`aineo.entry`'s `walk_record()`).
vim.keymap.set('n', '<Plug>(aineo-walk-record)', function()
  run(function()
    require('aineo.entry').walk_record()
  end)
end, { desc = 'aineo: end the walkthrough and ask the agent for its record' })

--- The `<Plug>` mappings of a proposal shown, a fix or written code, which
--- the keys of its buffer map to while it is shown, by the words after
--- `aineo-fix-` and `aineo-write-`: what each does to the proposal of its
--- own kind the buffer shows (`aineo.entry`'s `accept_fix()`, `reject_fix()`
--- and `toggle_fix_diff()`, given the kind).
local PROPOSAL_ACTIONS = {
  accept = 'accept_fix',
  reject = 'reject_fix',
  diff = 'toggle_fix_diff',
}

for _, kind in ipairs({ 'fix', 'write' }) do
  for words, action in pairs(PROPOSAL_ACTIONS) do
    vim.keymap.set('n', ('<Plug>(aineo-%s-%s)'):format(kind, words), function()
      run(function()
        require('aineo.entry')[action](kind)
      end)
    end, { desc = ('aineo: %s %s'):format(kind, words) })
  end
end

--- The `<Plug>` mappings of written code whose edits are proposals of their
--- own, which the keys of its buffer map to while it shows, by the words
--- after `aineo-write-`: accept and reject every proposal left
--- (`aineo.entry`'s `accept_all_written()` and `reject_all_written()`), and
--- move to the next and the previous one (`jump_to_written()`).
local WRITTEN_CODE_ACTIONS = {
  ['accept-all'] = function()
    require('aineo.entry').accept_all_written()
  end,
  ['reject-all'] = function()
    require('aineo.entry').reject_all_written()
  end,
  next = function()
    require('aineo.entry').jump_to_written('next')
  end,
  previous = function()
    require('aineo.entry').jump_to_written('previous')
  end,
}

for words, action in pairs(WRITTEN_CODE_ACTIONS) do
  vim.keymap.set('n', ('<Plug>(aineo-write-%s)'):format(words), function()
    run(action)
  end, { desc = 'aineo: write ' .. words })
end

--- The `<Plug>` mappings that jump to the next and the previous explanation
--- or issue of the current buffer, by the direction they go, in Normal,
--- Visual and Operator-pending mode (`aineo.entry`'s `jump_to_explanation()`).
for _, way in ipairs({ 'next', 'previous' }) do
  vim.keymap.set({ 'n', 'x', 'o' }, ('<Plug>(aineo-explain-%s)'):format(way), function()
    run(function()
      require('aineo.entry').jump_to_explanation(way)
    end)
  end, { desc = 'aineo: jump to the ' .. way .. ' explanation or issue' })
end

--- The keys that leave the mode a twin (`map_terminal_prefix()`) is pressed
--- in, Terminal mode (`t`) or Insert mode (`i`), for Normal mode. In Terminal
--- mode Neovim's own, which are not mapped. In Insert mode `<Esc>`'s effect:
--- `<C-]>` first expands an abbreviation before the cursor, and `<Esc>`
--- repeats an insert by its count, which `<C-\><C-n>` does neither.
local LEAVE_MODE = { t = '<C-\\><C-n>', i = '<C-]><Esc>' }

--- Whether `keys`, written as in a mapping, have a global mapping in
--- `mode`: `n` for Normal mode, `x` for Visual mode, `t` for Terminal mode
--- or `i` for Insert mode. A mapping local to a buffer does not count: it
--- wins in its own buffer only. A mapping's keys are compared in both the
--- forms Neovim records: `lhsraw`, and `lhsrawalt`, where a Ctrl key such as
--- `<C-a>` has the one byte `nvim_replace_termcodes()` gives it.
---
---@param mode 'n'|'x'|'t'|'i'
---@param keys string
---@return boolean
local function has_global_mapping(mode, keys)
  local typed = vim.api.nvim_replace_termcodes(keys, true, true, true)
  return vim.iter(vim.api.nvim_get_keymap(mode)):any(function(mapping)
    return mapping.lhsraw == typed or mapping.lhsrawalt == typed
  end)
end

--- Maps `keys` in `mode` to the `<Plug>` mapping `plug` names, typed after
--- `typed_before`, unless the user has mapped `keys` globally in `mode`
--- already (`has_global_mapping()`). The mapping's description is the `:Aineo`
--- argument that does the same, as it is typed (`pane agent`), or the words of
--- the `<Plug>` mapping when there is none.
---
---@param mode 'n'|'x'|'t'|'i'
---@param keys string
---@param plug string the words after `aineo-` in the `<Plug>` mapping
---@param typed_before string keys typed before the `<Plug>` mapping, `''` for none
local function map_unless_mapped(mode, keys, plug, typed_before)
  if not has_global_mapping(mode, keys) then
    local command = plug:gsub('-', ' ')
    local described = vim.tbl_contains(ACTION_ARGUMENTS, command) and command or plug
    vim.keymap.set(
      mode,
      keys,
      typed_before .. plug_mapping(plug),
      { desc = 'aineo: ' .. described }
    )
  end
end

--- The rows of `aineo.keys` that are mapped in the editor after a prefix
--- (`aineo.keys`' `rows()`).
---
---@return aineo.keys.Row[]
local function prefixed_rows()
  return vim.tbl_filter(function(row)
    return row.scope == 'global'
  end, require('aineo.keys').rows())
end

--- Maps `prefix` followed by the keys of each row `aineo.keys` declares as
--- mapped in the editor (`prefixed_rows()`) to the row's `<Plug>` mapping, in
--- the modes the row names, but for each key sequence the user has mapped
--- globally in that mode already — a mapping of only the start of a sequence,
--- of a longer one, or in the other mode, does not count; maps nothing when
--- `prefix` is `false`. An action with no key there, `claim`, gets none.
---
---@param prefix string|false
local function map_prefix(prefix)
  if prefix == false then
    return
  end
  for _, row in ipairs(prefixed_rows()) do
    for mode in row.modes:gmatch('.') do
      map_unless_mapped(mode, prefix .. row.suffix, row.plug, '')
    end
  end
end

--- Maps `terminal_prefix` followed by the keys of each row that has a twin
--- (`prefixed_rows()`) in Terminal mode and in Insert mode to the keys that
--- leave that mode for Normal mode (`LEAVE_MODE`) and then the row's `<Plug>`
--- mapping, so that the action runs as it does from Normal mode. Skips each
--- key sequence the user has mapped globally in that mode already
--- (`map_unless_mapped()`) and, in a mode where the user has mapped
--- `terminal_prefix` alone globally, every twin: that key would otherwise
--- wait for the next key, and a twin's letter typed then would run aineo's
--- action. Maps nothing when `terminal_prefix` is `false`.
---
---@param terminal_prefix string|false
local function map_terminal_prefix(terminal_prefix)
  if terminal_prefix == false then
    return
  end
  for _, mode in ipairs({ 't', 'i' }) do
    if not has_global_mapping(mode, terminal_prefix) then
      for _, row in ipairs(prefixed_rows()) do
        if row.twin then
          map_unless_mapped(mode, terminal_prefix .. row.suffix, row.plug, LEAVE_MODE[mode])
        end
      end
    end
  end
end

--- Maps the keys the configuration `config` names: the prefix's
--- (`map_prefix()`) and the terminal prefix's (`map_terminal_prefix()`).
---
---@param config table the resolved configuration
local function map_keys(config)
  map_prefix(config.prefix)
  map_terminal_prefix(config.terminal_prefix)
end

--- Whether Neovim read its standard input into a buffer as it started
--- (`StdinReadPost`), as `echo text | nvim` does.
local read_stdin = false

--- A short option that gives the editor something to do besides edit, alone
--- or after other short options in one argument, its value attached or not
--- (`-c`, `-clet x = 1`, `-Rc`): `-c` a command to run, `-S` a session to
--- restore, `-e` Ex mode, `-E` improved Ex mode, `-s` keys to type from a
--- script.
local TASK_OPTION = '^%-%a*[cSesE]'

--- Whether the editor was started with something to do besides edit: a
--- `TASK_OPTION`, or a command given as `+…`. The value of an option such
--- as `--cmd` counts too when it looks like one.
---
---@param argv string[] the editor's start arguments, `v:argv`
---@return boolean
local function has_startup_task(argv)
  return vim.iter(argv):skip(1):any(function(argument)
    return argument:match(TASK_OPTION) ~= nil or vim.startswith(argument, '+')
  end)
end

--- What makes a start other than a bare, interactive `nvim`, in the order
--- they are looked for, each named by the reason the autostart records: no
--- user interface attached, a file to edit, its standard input read,
--- something else to do (`has_startup_task()`), and running inside aineo's
--- own Claude terminal, which sets `$AINEO_CHILD`.
---@type { reason: string, holds: fun(): boolean }[]
local NOT_BARE_INTERACTIVE = {
  {
    reason = 'no-ui',
    holds = function()
      return #vim.api.nvim_list_uis() == 0
    end,
  },
  {
    reason = 'file-argument',
    holds = function()
      return vim.fn.argc() > 0
    end,
  },
  {
    reason = 'stdin',
    holds = function()
      return read_stdin
    end,
  },
  {
    reason = 'startup-task',
    holds = function()
      return has_startup_task(vim.v.argv)
    end,
  },
  {
    reason = 'inside-claude',
    holds = function()
      return vim.env.AINEO_CHILD ~= nil
    end,
  },
}

--- Why the editor has not started as a bare, interactive `nvim` — the first
--- of `NOT_BARE_INTERACTIVE` that holds — or `nil` when it has.
---
---@return string|nil reason
local function why_not_bare_interactive()
  local found = vim.iter(NOT_BARE_INTERACTIVE):find(function(condition)
    return condition.holds()
  end)
  return found and found.reason
end

--- Records what the autostart decided at startup, and why, in the editor
--- variable `vim.g.aineo_startup`, which `:checkhealth aineo` reads:
--- `{ reason = reason, failure = failure }`. The reasons: `starting`, from
--- the moment this file is sourced until the editor has started; `opening`,
--- once the autostart has decided to open the layout, until it has tried;
--- then `opened`, `open-failed`, `autostart-off`, `wrong-setting`,
--- `session-restored`, or one of `NOT_BARE_INTERACTIVE`. When this file is
--- sourced after the editor has started: `mapping-late`, until the scheduled
--- callback that maps the prefix has run, then `sourced-late`.
---
---@param reason string
---@param failure? string the error line an open that failed told the user
local function record_startup(reason, failure)
  vim.g.aineo_startup = { reason = reason, failure = failure }
end

--- Opens the layout as `:Aineo open` does (`run_action()`), unless a session
--- has been restored (`v:this_session` is set), as a plugin such as
--- auto-session or persistence.nvim restores one from its own `VimEnter`
--- autocommand: the session's windows are the user's to keep, and the first
--- open then reopens no folder's tabs (`aineo.entry`'s
--- `forgo_tab_reopening()`). Records which it was, and whether the open
--- failed (`record_startup()`).
local function open_unless_session_restored()
  if vim.v.this_session ~= '' then
    require('aineo.entry').forgo_tab_reopening()
    record_startup('session-restored')
    return
  end
  local opened, failure = run_action('open')
  if opened then
    record_startup('opened')
  else
    record_startup('open-failed', failure)
  end
end

--- Opens the layout as `open_unless_session_restored()` does, once a
--- startup dashboard has shown: two scheduled callbacks after the one that
--- calls this at `VimEnter`, so after whatever the `VimEnter` and `UIEnter`
--- autocommands show, directly or from a callback they schedule —
--- snacks.nvim's, alpha's, dashboard-nvim's and mini.starter's dashboards
--- among them. The layout then replaces the dashboard's window.
local function open_after_dashboards()
  vim.schedule(function()
    vim.schedule(open_unless_session_restored)
  end)
end

--- aineo's configuration with the office's settings among them
--- (`aineo.entry`'s `office_settings()`, which finds the office): what the
--- layout reads as it opens. Raises its error naming the setting that is
--- wrong.
---
---@return table
local function resolved_config_with_the_office()
  local config = require('aineo.config')
  return (
    config.resolve_config(
      vim.g.aineo,
      config.recorded_setup_options(),
      require('aineo.entry').office_settings()
    )
  )
end

--- The configuration `resolve` gives; when it raises, the startup is recorded
--- as `wrong-setting` and its error raised again.
---
---@param resolve fun(): table
---@return table config
local function resolved_at_startup(resolve)
  local resolved, config = pcall(resolve)
  if not resolved then
    record_startup('wrong-setting')
    error(config, 0)
  end
  return config
end

--- What the editor does once it has started: maps the prefix the
--- configuration names, and opens the layout when `autostart` is set and the
--- start is bare and interactive (`open_after_dashboards()`), recording
--- its decision, or why it does not open (`record_startup()`). Raises the
--- configuration's error, recorded as `wrong-setting`, when a setting is
--- wrong, and then maps nothing. The office's settings are checked only
--- when the layout is about to open, which finds the office then.
local function start_up()
  local config = resolved_at_startup(resolved_config)
  local refusal = config.autostart and why_not_bare_interactive() or nil
  if config.autostart and not refusal then
    resolved_at_startup(resolved_config_with_the_office)
  end
  map_keys(config)
  if not config.autostart then
    record_startup('autostart-off')
    return
  end
  if refusal then
    record_startup(refusal)
    return
  end
  record_startup('opening')
  open_after_dashboards()
end

vim.api.nvim_create_autocmd('User', {
  group = vim.api.nvim_create_augroup('aineo.setup', {}),
  pattern = 'AineoSetup',
  nested = true,
  desc = 'aineo: make the explorer column of every tab what setup() set',
  callback = function()
    if package.loaded['aineo.entry'] then
      require('aineo.entry').apply_explorer_column_setting()
    end
  end,
})

if vim.v.vim_did_enter == 1 then
  record_startup('mapping-late')
  vim.schedule(function()
    run(function()
      map_keys(resolved_config())
    end)
    record_startup('sourced-late')
  end)
else
  record_startup('starting')
  local group = vim.api.nvim_create_augroup('aineo', {})
  vim.api.nvim_create_autocmd('StdinReadPost', {
    group = group,
    once = true,
    callback = function()
      read_stdin = true
    end,
  })
  vim.api.nvim_create_autocmd('VimEnter', {
    group = group,
    once = true,
    callback = function()
      run(start_up)
    end,
  })
end

--- What `:Aineo` tells the user when it is given a range for a subcommand
--- that takes none (`RANGE_SUBCOMMANDS`).
local RANGE_REFUSAL = 'aineo: only :Aineo explain and :Aineo write take a range'

--- Does what `:Aineo explain` does with `words`, the words after it, and
--- `range`, the lines given, or `nil` for the whole buffer: `tools` explains
--- with read-only tools, `issues` asks for potential issues instead, alone or
--- followed by `tools`, `new` ends the words and asks again whatever answer
--- is kept, `clear` cleans the buffer as `\vc` does, no word explains
--- the code alone. Any other word is told as `:Aineo` tells its usage.
---
---@param words string[]
---@param range integer[]|nil
local function explain(words, range)
  local clears = #words == 1 and words[1] == 'clear'
  local rest = vim.list_slice(words)
  local kind = table.remove(rest, 1) == 'issues' and 'issues' or nil
  if not kind then
    rest = vim.list_slice(words)
  end
  local tools = rest[1] == 'tools'
  if tools then
    table.remove(rest, 1)
  end
  local fresh = rest[1] == 'new'
  if fresh then
    table.remove(rest, 1)
  end
  if not clears and #rest > 0 then
    vim.notify(usage({ 'explain' }), vim.log.levels.ERROR)
    return
  end
  run(function()
    if clears then
      require('aineo.entry').clear_explanations()
      return
    end
    require('aineo.entry').explain({ tools = tools, kind = kind, fresh = fresh, range = range })
  end)
end

--- Does what `:Aineo write` does with `words`, the words after it, and
--- `range`, the lines given, or `nil` for none: writes code for the request
--- the lines of `range` hold, else for one typed in a float, below the
--- cursor's line, from the file alone, or reading the project after `deep`
--- (`aineo.entry`'s `write()`). Any other word is told as `:Aineo` tells its
--- usage.
---
---@param words string[]
---@param range integer[]|nil
local function write(words, range)
  local deep = #words == 1 and words[1] == 'deep'
  if #words > 0 and not deep then
    vim.notify(usage({ 'write' }), vim.log.levels.ERROR)
    return
  end
  run(function()
    require('aineo.entry').write({ deep = deep, range = range })
  end)
end

--- What `:Aineo` does for each subcommand that takes a range
--- (`RANGE_SUBCOMMANDS`), given the words after it and the range.
local RANGE_ACTIONS = { explain = explain, write = write }

vim.api.nvim_create_user_command('Aineo', function(command)
  local range_action = RANGE_ACTIONS[command.fargs[1]]
  if command.range > 0 and not range_action then
    vim.notify(RANGE_REFUSAL, vim.log.levels.ERROR)
    return
  end
  if range_action then
    local range = command.range > 0 and { command.line1, command.line2 } or nil
    range_action(vim.list_slice(command.fargs, 2), range)
    return
  end
  local argument = table.concat(command.fargs, ' ')
  if vim.tbl_contains(ACTION_ARGUMENTS, argument) then
    run_action(argument)
    return
  end
  local office_action = office_action_of(command.fargs)
  if office_action then
    run(function()
      require('aineo.entry')[office_action](command.fargs[3])
    end)
    return
  end
  if command.fargs[1] == 'claim' and #command.fargs == 2 then
    run(function()
      require('aineo.entry').claim_in_current_tab(command.fargs[2])
    end)
    return
  end
  if command.fargs[1] == 'tab' and #command.fargs == 2 and command.fargs[2]:match('^%d+$') then
    run(function()
      require('aineo.entry').jump_to_tab(tonumber(command.fargs[2]), command.fargs[2])
    end)
    return
  end
  vim.notify(usage(command.fargs), vim.log.levels.ERROR)
end, {
  nargs = '*',
  range = true,
  bar = true,
  complete = complete_subcommand,
  desc = 'aineo: send, open, report, input, claude, claude-numbers, panel-numbers, sessions, new, pane agent|changes|terminal|run|explorer, explorer column, run shell, claim [id], tab new|close|{n}, diff close, find, zoom or zoom full, focus, terminal share|unshare, layout swap|left|right|mirror|vertical|horizontal|auto, [range]explain [issues] [tools] [new]|clear, [range]write [deep], office [check|states|preview [name]|new name|pack [name]|reset], cheatsheet',
})
