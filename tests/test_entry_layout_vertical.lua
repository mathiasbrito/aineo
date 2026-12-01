local MiniTest = require('mini.test')
local claude_session = dofile('tests/helpers/claude_session.lua')
local entry = dofile('tests/helpers/entry.lua')
local git_repo = dofile('tests/helpers/git_repo.lua')
local tabs = dofile('tests/helpers/entry_tabs.lua')

local eq = MiniTest.expect.equality

local child = MiniTest.new_child_neovim()

--- The Lua that ends, in the child, the process of every terminal by a
--- hangup, and waits for each to end, at most 5 s each.
local END_TERMINALS = [[
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buffer].buftype == 'terminal' then
      local job = vim.b[buffer].terminal_job_id
      vim.fn.jobstop(job)
      vim.fn.jobwait({ job }, 5000)
    end
  end
]]

--- Stops the child, once the fake Claude Codes it runs, if any, have ended by
--- a hangup (`END_TERMINALS`).
local function stop_the_child()
  if child.is_running() then
    pcall(child.lua, END_TERMINALS)
  end
  pcall(child.stop)
end

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      stop_the_child()
      entry.restart(child)
    end,
    post_once = stop_the_child,
  },
})

--- A portrait screen: fewer columns than twice its lines.
local PORTRAIT_COLUMNS = 100
local PORTRAIT_LINES = 60

--- The rows the windows of the portrait screen share, their status lines
--- included: every line but the tab line's and the command line's.
local PORTRAIT_ROWS = PORTRAIT_LINES - 2

--- The first row the windows take, below the tab line aineo shows.
local TOP = 1

--- What the layout's windows show in bands under the agent pane, without an
--- explorer column, as `entry.windows()` reads them: the Report over Input,
--- then Claude Code, all at the left edge.
local BANDS = { 'aineo://report', 'aineo://input', 'terminal' }

--- What they show in columns, Claude Code on the left.
local COLUMNS = { 'terminal', 'aineo://report', 'aineo://input' }

--- Turns the child's screen portrait.
local function turn_portrait()
  child.o.columns = PORTRAIT_COLUMNS
  child.o.lines = PORTRAIT_LINES
end

--- Makes the repository `layout-vertical-<name>`, holding `README.md`,
--- starts the child in it with the fake `claude` and every layout setting at
--- aineo's default but those `settings` names, and opens the layout once
--- Claude Code is ready; returns the path of `README.md`.
---
---@param name string
---@param settings? table more of `vim.g.aineo`
---@return string readme
local function open_in_repository(name, settings)
  local top = git_repo.create('layout-vertical-' .. name, { ['README.md'] = { 'readme' } })
  child.lua('for name, value in pairs(...) do vim.env[name] = value end', { git_repo.ENVIRONMENT })
  child.cmd('cd ' .. vim.fn.fnameescape(top))
  entry.use_fake_with_default_layout(
    child,
    claude_session.fake('layout-vertical-' .. name, 'ready'),
    settings
  )
  child.cmd('Aineo open')
  claude_session.wait_for_status(child, 'ready')
  return vim.fs.joinpath(top, 'README.md')
end

--- Opens the layout with the fake `claude` under `name`, without the
--- explorer column, and waits until Claude Code is ready.
---
---@param name string
---@param settings? table more of `vim.g.aineo`
local function open_layout(name, settings)
  entry.use_fake(child, claude_session.fake('layout-vertical-' .. name, 'ready'), settings)
  child.cmd('Aineo open')
  claude_session.wait_for_status(child, 'ready')
end

--- Where the window showing `name` sits, as `entry.windows()` names what a
--- window shows: its row and column from the top left, and its size.
---
---@param name string
---@return { row: integer, col: integer, width: integer, height: integer }
local function box_of(name)
  return child.lua_get(
    [[(function(name)
      for _, window in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        local buffer = vim.api.nvim_win_get_buf(window)
        local shown = vim.bo[buffer].buftype == 'terminal' and 'terminal'
          or vim.api.nvim_buf_get_name(buffer)
        if shown == name and vim.api.nvim_win_get_config(window).relative == '' then
          local position = vim.api.nvim_win_get_position(window)
          return {
            row = position[1],
            col = position[2],
            width = vim.api.nvim_win_get_width(window),
            height = vim.api.nvim_win_get_height(window),
          }
        end
      end
    end)(...)]],
    { name }
  )
end

--- Moves the cursor to the first window showing the buffer named `name`.
---
---@param name string
local function enter_window_of(name)
  child.lua([[vim.api.nvim_set_current_win(vim.fn.win_findbuf(vim.fn.bufnr(...))[1])]], { name })
end

--- What the windows of the child's current tab page show, as
--- `entry.windows()` orders them, a copy's name read without the number it
--- ends in (`entry_tabs`' `windows_of_tab()`).
---
---@return string[]
local function windows()
  return tabs.windows_of_tab(child, tabs.current_tab(child))
end

--- Waits, at most ten seconds, until the child's windows show `names`
--- (`windows()`), and returns what they show then.
---
---@param names string[]
---@return string[]
local function wait_for_windows(names)
  vim.wait(10000, function()
    return vim.deep_equal(windows(), names)
  end, 20)
  return windows()
end

T['the default layout'] = MiniTest.new_set()

T['the default layout']['lies in bands on a screen taller than wide'] = function()
  turn_portrait()

  open_in_repository('default')

  local report, explorer, claude =
    box_of('aineo://report'), box_of('aineo://explorer'), box_of('terminal')
  eq({ report.row, report.col, explorer.row }, { TOP, 0, TOP })
  eq(explorer.col + explorer.width, PORTRAIT_COLUMNS)
  eq({ claude.row, claude.width }, { TOP + explorer.height + 1, PORTRAIT_COLUMNS })
end

T['the default layout']['opens a file picked in the explorer column in the band between'] = function()
  turn_portrait()
  local readme = open_in_repository('from-explorer')
  enter_window_of('aineo://explorer')

  child.cmd('edit ' .. vim.fn.fnameescape(readme))

  vim.wait(10000, function()
    return box_of(readme) ~= vim.NIL and box_of(readme).width == PORTRAIT_COLUMNS
  end, 20)
  local file, explorer, claude = box_of(readme), box_of('aineo://explorer'), box_of('terminal')
  eq({ file.row, file.width }, { TOP + explorer.height + 1, PORTRAIT_COLUMNS })
  eq(claude.row, file.row + file.height + 1)
end

T['the default layout']['opens a file picked in the changes pane in the band between'] = function()
  turn_portrait()
  local readme = open_in_repository('from-changes')
  entry.press(child, '\\g')
  child.lua([[vim.api.nvim_set_current_win(vim.fn.win_getid(1))]])
  eq(child.lua_get('vim.fn.win_screenpos(0)'), { TOP + 1, 1 })

  child.cmd('edit ' .. vim.fn.fnameescape(readme))

  vim.wait(10000, function()
    return box_of(readme) ~= vim.NIL and box_of(readme).width == PORTRAIT_COLUMNS
  end, 20)
  local file, claude = box_of(readme), box_of('terminal')
  eq(file.width, PORTRAIT_COLUMNS)
  eq(claude.row, file.row + file.height + 1)
end

T['the default layout']['gives the rows back as q closes the file band'] = function()
  turn_portrait()
  local readme = open_in_repository('closing')
  enter_window_of('aineo://explorer')
  child.cmd('edit ' .. vim.fn.fnameescape(readme))
  vim.wait(10000, function()
    return box_of(readme) ~= vim.NIL
  end, 20)
  enter_window_of('aineo://explorer')

  entry.press(child, 'q')

  eq(box_of(readme), vim.NIL)
  eq(math.abs(box_of('terminal').height + 1 - PORTRAIT_ROWS / 2) <= 1, true)
end

--- Each way to lay the layout out in bands, as a set's `parametrize`: its
--- name, and the function that does it.
local WAYS_TO_BANDS = {
  {
    'running :Aineo layout vertical',
    function()
      entry.command(child, 'Aineo layout vertical')
    end,
  },
  {
    'pressing <Plug>(aineo-layout-vertical)',
    function()
      entry.press(child, '<Plug>(aineo-layout-vertical)')
    end,
  },
}

T['laying the layout out in bands'] = MiniTest.new_set({ parametrize = WAYS_TO_BANDS })

T['laying the layout out in bands']['stacks a wide screen’s layout, by'] = function(_, way)
  open_layout('to-bands')
  eq(windows(), COLUMNS)

  way()

  eq(wait_for_windows(BANDS), BANDS)
  eq(box_of('terminal').width, entry.COLUMNS)
  eq(entry.messages(child), {})
end

--- Each way to lay the layout out in columns, as a set's `parametrize`.
local WAYS_TO_COLUMNS = {
  {
    'running :Aineo layout horizontal',
    function()
      entry.command(child, 'Aineo layout horizontal')
    end,
  },
  {
    'pressing <Plug>(aineo-layout-horizontal)',
    function()
      entry.press(child, '<Plug>(aineo-layout-horizontal)')
    end,
  },
}

T['laying the layout out in columns'] = MiniTest.new_set({ parametrize = WAYS_TO_COLUMNS })

T['laying the layout out in columns']['lays a portrait screen’s layout side by side, by'] = function(
  _,
  way
)
  turn_portrait()
  open_layout('to-columns')
  eq(windows(), BANDS)

  way()

  eq(wait_for_windows(COLUMNS), COLUMNS)
end

T['laying the layout out by the screen'] = MiniTest.new_set()

T['laying the layout out by the screen']['follows the screen again after a fixed orientation'] = function()
  open_layout('to-auto')
  entry.command(child, 'Aineo layout vertical')
  wait_for_windows(BANDS)

  entry.press(child, '<Plug>(aineo-layout-auto)')

  eq(wait_for_windows(COLUMNS), COLUMNS)
end

T['laying the layout out by the screen']['turns every aineo tab as the screen turns'] = function()
  local _, first = tabs.open_first_tab(child, 'layout-vertical-auto-tabs')
  tabs.use_next_fake(child, tabs.fake('layout-vertical-auto-tabs-second'))
  child.cmd('Aineo tab new')
  claude_session.wait_for_status(child, 'ready')
  local draft = child.lua_get([[require('aineo.layout').input_buffer()]])
  child.api.nvim_buf_set_lines(draft, 0, -1, true, { 'kept' })

  turn_portrait()
  child.cmd('tabfirst')

  eq(wait_for_windows(BANDS), BANDS)
  child.cmd('tablast')
  eq(wait_for_windows(BANDS), BANDS)
  eq(child.api.nvim_buf_get_lines(draft, 0, -1, true), { 'kept' })
  eq(#claude_session.wait_for_starts(first, 1), 1)
end

T['laying the layout out by the screen']['is kept for a tab opened later'] = function()
  open_layout('later')
  entry.command(child, 'Aineo layout vertical')

  tabs.use_next_fake(child, tabs.fake('layout-vertical-later-second'))
  child.cmd('Aineo tab new')
  claude_session.wait_for_status(child, 'ready')

  eq(wait_for_windows(BANDS), BANDS)
end

T['the setting layout.orientation'] = MiniTest.new_set()

T['the setting layout.orientation']['lays a wide screen’s layout in bands when vertical'] = function()
  open_layout('setting', { layout = { orientation = 'vertical' } })

  eq(wait_for_windows(BANDS), BANDS)
end

T['the setting layout.orientation']['lays a portrait screen’s layout in columns when horizontal'] = function()
  turn_portrait()

  open_layout('setting-horizontal', { layout = { orientation = 'horizontal' } })

  eq(wait_for_windows(COLUMNS), COLUMNS)
end

return T
