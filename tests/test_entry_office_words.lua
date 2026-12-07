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

--- The quickfix list of the child: its title and the text of its items.
---
---@return { title: string, texts: string[] }
local function quickfix()
  return child.lua_get([[(function()
    local list = vim.fn.getqflist({ title = true, items = true })
    return {
      title = list.title,
      texts = vim.tbl_map(function(item)
        return item.text
      end, list.items),
    }
  end)()]])
end

--- Whether the child shows a quickfix window.
---
---@return boolean
local function shows_quickfix()
  return child.lua_get([[vim.fn.getqflist({ winid = 0 }).winid ~= 0]])
end

--- The lines of the child's current buffer.
---
---@return string[]
local function current_lines()
  return child.api.nvim_buf_get_lines(0, 0, -1, false)
end

--- The folder `:Aineo office new` makes packs in: `aineo-office` in the
--- child's configuration directory.
---
---@return string
local function own_folder()
  return vim.fs.joinpath(child.fn.stdpath('config'), 'aineo-office')
end

T[':Aineo office reset'] = MiniTest.new_set()

T[':Aineo office reset']['asks the office of the aineo tab to reset'] = function()
  office_stub.install(child)
  open_layout('office-reset')

  entry.command(child, 'Aineo office reset')

  eq(office_stub.told(child).reset, 1)
end

T[':Aineo office reset']['tells the user when there is no aineo tab, and asks no office'] = function()
  office_stub.install(child)

  entry.command(child, 'Aineo office reset')

  eq(entry.messages(child), { { message = NO_TAB, level = vim.log.levels.WARN } })
  eq(office_stub.offices_made(child), 0)
end

T[':Aineo office reset']['refuses a word after it, and says what it takes'] = function()
  entry.command(child, 'Aineo office reset now')

  eq(entry.messages(child), { { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR } })
end

T[':Aineo office preview'] = MiniTest.new_set()

T[':Aineo office preview']['asks the office of the aineo tab to preview the pack it is given, or none'] = function()
  office_stub.install(child)
  open_layout('office-preview')

  entry.command(child, 'Aineo office preview')
  entry.command(child, 'Aineo office preview alt')

  eq(office_stub.told(child).previewed, { vim.NIL, 'alt' })
end

T[':Aineo office preview']['tells the user when there is no aineo tab, and asks no office'] = function()
  office_stub.install(child)

  entry.command(child, 'Aineo office preview')

  eq(entry.messages(child), { { message = NO_TAB, level = vim.log.levels.WARN } })
  eq(office_stub.offices_made(child), 0)
end

T[':Aineo office preview']['refuses more than a pack’s name, and says what it takes'] = function()
  entry.command(child, 'Aineo office preview alt beta')

  eq(entry.messages(child), { { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR } })
end

T[':Aineo office check'] = MiniTest.new_set()

T[':Aineo office check']['lists the problems the office gives in the quickfix list, and opens it'] = function()
  office_stub.install(child, {
    problems = { { file = '/packs/alt/pack.lua', line = 3, message = 'about is no text' } },
  })

  entry.command(child, 'Aineo office check alt')

  eq(quickfix(), { title = 'aineo office check alt', texts = { 'about is no text' } })
  eq(shows_quickfix(), true)
end

T[':Aineo office check']['says the pack has no problem, and lists none, when the office gives none'] = function()
  office_stub.install(child)

  entry.command(child, 'Aineo office check alt')

  eq(entry.messages(child), {
    { message = 'aineo: the office pack “alt” has no problem', level = vim.log.levels.INFO },
  })
  eq(shows_quickfix(), false)
end

T[':Aineo office check']['checks the pack office.pack names, with the art files of office.pieces, when it is given none'] = function()
  child.lua(
    [[vim.g.aineo = { autostart = false, office = { pack = { 'mine', 'alt' }, pieces = { desk = '/art/desk.txt' } } }]]
  )
  office_stub.install(child)

  entry.command(child, 'Aineo office check')

  eq(office_stub.told(child).checked, {
    { name = 'mine', replaced_pieces = { desk = '/art/desk.txt' } },
  })
end

T[':Aineo office check']['refuses more than a pack’s name, and says what it takes'] = function()
  entry.command(child, 'Aineo office check alt beta')
  entry.command(child, 'Aineo office checks')

  eq(entry.messages(child), {
    { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR },
    { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR },
  })
end

T[':Aineo office states'] = MiniTest.new_set()

T[':Aineo office states']['lists what the office describes of the pack in a window of its own that cannot be changed'] = function()
  office_stub.install(child)
  local windows_before = #child.api.nvim_list_wins()

  entry.command(child, 'Aineo office states stand_in')

  eq(current_lines(), { 'pack stand_in', 'state one', 'state two' })
  eq(#child.api.nvim_list_wins(), windows_before + 1)
  eq(child.bo.modifiable, false)
  eq(child.bo.buftype, 'nofile')
end

T[':Aineo office states']['lists the pack the setting office.pack names when it is given none'] = function()
  child.lua([[vim.g.aineo = { autostart = false, office = { pack = 'stand_in' } }]])
  office_stub.install(child)

  entry.command(child, 'Aineo office states')

  eq(current_lines()[1], 'pack stand_in')
end

T[':Aineo office states']['says it cannot list a pack the office cannot load, and opens no window'] = function()
  office_stub.install(child)
  local windows_before = #child.api.nvim_list_wins()

  entry.command(child, 'Aineo office states nowhere')

  eq(entry.messages(child), {
    {
      message = 'aineo: cannot list the states of the office pack “nowhere”: the stand-in cannot use “nowhere”',
      level = vim.log.levels.ERROR,
    },
  })
  eq(#child.api.nvim_list_wins(), windows_before)
end

T[':Aineo office new'] = MiniTest.new_set()

T[':Aineo office new']['asks the office to make the pack in aineo-office of the configuration directory, and says where it is'] = function()
  office_stub.install(child)

  entry.command(child, 'Aineo office new mine')

  eq(office_stub.told(child).started, { { name = 'mine', into = own_folder() } })
  eq(entry.messages(child), {
    {
      message = ("aineo: the office pack “mine” is in %s; set office.pack to 'mine' to draw it, and use :Aineo office check mine and :Aineo office preview mine while you change it"):format(
        vim.fs.joinpath(own_folder(), 'mine')
      ),
      level = vim.log.levels.INFO,
    },
  })
end

T[':Aineo office new']['says why the office did not make the pack'] = function()
  office_stub.install(child, { start_refusal = 'there is already a pack named “mine”' })

  entry.command(child, 'Aineo office new mine')

  eq(entry.messages(child), {
    {
      message = 'aineo: cannot make the office pack “mine”: there is already a pack named “mine”',
      level = vim.log.levels.ERROR,
    },
  })
end

T[':Aineo office new']['needs a name, and only one'] = function()
  entry.command(child, 'Aineo office new')
  entry.command(child, 'Aineo office new one two')

  eq(entry.messages(child), {
    { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR },
    { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR },
  })
end

T[':Aineo office pack'] = MiniTest.new_set()

T[':Aineo office pack']['makes the offices draw a pack the office can load, and says so'] = function()
  office_stub.install(child)
  open_layout('office-pack-use')

  entry.command(child, 'Aineo office pack stand_in')

  eq(office_stub.told(child).reloaded, 1)
  eq(office_stub.told(child).loaded[1].name, 'stand_in')
  eq(child.lua_get(office_stub.LAST_TAB .. '.settings().pack'), 'stand_in')
  eq(entry.messages(child), {
    {
      message = 'aineo: the office draws the pack “stand_in” from now on',
      level = vim.log.levels.INFO,
    },
  })
end

T[':Aineo office pack']['tells an error for a pack the office cannot load, and changes nothing'] = function()
  office_stub.install(child)
  open_layout('office-pack-refused')

  entry.command(child, 'Aineo office pack nowhere')

  eq(office_stub.told(child).reloaded, 0)
  eq(child.lua_get(office_stub.LAST_TAB .. '.settings().pack'), 'default')
  eq(entry.messages(child), {
    {
      message = 'aineo: cannot use the office pack “nowhere”: the stand-in cannot use “nowhere”',
      level = vim.log.levels.ERROR,
    },
  })
end

T[':Aineo office pack']['tells the pack in use and where it comes from, when given no name'] = function()
  office_stub.install(child)

  entry.command(child, 'Aineo office pack')
  entry.command(child, 'Aineo office pack stand_in')
  child.lua([[_G.entry_test_messages = {}]])
  entry.command(child, 'Aineo office pack')

  eq(entry.messages(child), {
    {
      message = 'aineo: the office pack in use is “stand_in”, from :Aineo office pack',
      level = vim.log.levels.INFO,
    },
  })
end

T[':Aineo office pack']['refuses more than a pack’s name, and says what it takes'] = function()
  entry.command(child, 'Aineo office pack alt beta')

  eq(entry.messages(child), { { message = entry.OFFICE_USAGE, level = vim.log.levels.ERROR } })
end

T[':Aineo office completion'] = MiniTest.new_set()

T[':Aineo office completion']['offers its words after office'] = function()
  eq(
    child.fn.getcompletion('Aineo office ', 'cmdline'),
    { 'check', 'states', 'preview', 'new', 'pack', 'reset' }
  )
end

T[':Aineo office completion']['offers the packs the office finds after check, states, preview and pack, and nothing after new or reset'] = function()
  office_stub.install(child, { pack_names = { 'alt', 'default' } })

  eq(child.fn.getcompletion('Aineo office check ', 'cmdline'), { 'alt', 'default' })
  eq(child.fn.getcompletion('Aineo office states ', 'cmdline'), { 'alt', 'default' })
  eq(child.fn.getcompletion('Aineo office preview ', 'cmdline'), { 'alt', 'default' })
  eq(child.fn.getcompletion('Aineo office pack a', 'cmdline'), { 'alt' })
  eq(child.fn.getcompletion('Aineo office new ', 'cmdline'), {})
  eq(child.fn.getcompletion('Aineo office reset ', 'cmdline'), {})
end

return T
