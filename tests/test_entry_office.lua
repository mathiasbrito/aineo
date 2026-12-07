local MiniTest = require('mini.test')
local claude_session = dofile('tests/helpers/claude_session.lua')
local entry = dofile('tests/helpers/entry.lua')
local office_stub = dofile('tests/helpers/office_stub.lua')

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

--- Stops the child, once the fake Claude Code it runs, if any, has ended by a
--- hangup (`END_TERMINALS`).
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
      office_stub.install(child)
    end,
    post_once = stop_the_child,
  },
})

--- What `:Aineo office` tells the user when no aineo tab exists.
local NO_TAB = 'aineo: there is no aineo tab to show the office in'

--- Opens the layout in the child with aineo running the fake `claude` in its
--- `ready` mode under `name`, and waits until Claude Code is ready.
---
---@param name string the case's own name for its files, starting `office-`
---@param settings? table more of `vim.g.aineo`
local function open_layout(name, settings)
  entry.use_fake(child, claude_session.fake(name, 'ready'), settings)
  child.cmd('Aineo open')
  claude_session.wait_for_status(child, 'ready')
end

--- Each way to ask for the office, as a set's `parametrize`: its name, and
--- the function that asks.
local DOORS = {
  {
    'the command :Aineo office',
    function()
      entry.command(child, 'Aineo office')
    end,
  },
  {
    'pressing <Plug>(aineo-office)',
    function()
      entry.press(child, '<Plug>(aineo-office)')
    end,
  },
  {
    'pressing \\O',
    function()
      entry.press(child, '\\O')
    end,
  },
}

T['showing the office'] = MiniTest.new_set({ parametrize = DOORS })

T['showing the office']['asks the office of the tab to show, once each time it is asked for'] = function(
  _,
  ask
)
  open_layout('office-shows')

  ask()
  ask()

  eq(office_stub.told(child).made, 1)
  eq(office_stub.told(child).shown, 2)
end

T['what the office is handed'] = MiniTest.new_set()

T['what the office is handed']['is a host of the version of the office API aineo speaks'] = function()
  open_layout('office-host')

  eq(office_stub.told(child).host_versions, { 1 })
end

T['what the office is handed']['is the classes of commands of office.commands'] = function()
  open_layout('office-commands', { office = { commands = { tests = { 'just check' } } } })

  eq(office_stub.told(child).settings.commands, { tests = { 'just check' } })
end

T['what the office is handed']['is the default the office gives a setting that is not set'] = function()
  open_layout('office-default-commands')

  eq(office_stub.told(child).settings.commands, { tests = { 'make test' } })
end

T['what the office is handed']['is the classes of commands that setup() was given'] = function()
  open_layout('office-setup-commands')
  child.lua([[require('aineo').setup({ office = { commands = { tests = { 'just check' } } } })]])

  local commands = child.lua_get(office_stub.LAST_TAB .. '.settings().commands')

  eq(commands, { tests = { 'just check' } })
end

T['what the office is handed']['is the pack office.pack names'] = function()
  open_layout('office-pack', { office = { pack = 'alt' } })

  eq(office_stub.told(child).settings.pack, 'alt')
end

T['what the office is handed']['is the area of the layout’s panes column, asked each time'] = function()
  open_layout('office-area')

  eq(
    child.lua_get(office_stub.LAST_TAB .. '.right_side()'),
    child.lua_get([[require('aineo.layout').right_column_area()]])
  )
end

T['without an aineo tab'] = MiniTest.new_set()

T['without an aineo tab']['says there is no tab to show the office in, and asks no office'] = function()
  entry.command(child, 'Aineo office')

  eq(entry.messages(child), { { message = NO_TAB, level = vim.log.levels.WARN } })
  eq(office_stub.offices_made(child), 0)
end

return T
