local MiniTest = require('mini.test')
local children = dofile('tests/helpers/child.lua')
local entry_shell = dofile('tests/helpers/entry_shell.lua')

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

--- Stops the child, once the processes of its terminals have ended by a
--- hangup (`END_TERMINALS`).
local function stop_the_child()
  if child.is_running() then
    pcall(child.lua, END_TERMINALS)
  end
  pcall(child.stop)
end

--- Restarts the child with two stand-ins for tabs, `_G.tabs[1]` and
--- `_G.tabs[2]`, each a shell home and a run home of its own, which is what
--- a read tool's call needs of a tab; the child's `'shell'` is
--- `entry_shell.PRINTING_SHELL`.
local function restart_with_two_tabs()
  stop_the_child()
  children.restart(child)
  child.o.shell = entry_shell.PRINTING_SHELL
  child.lua([[
    _G.tabs = {}
    for index = 1, 2 do
      _G.tabs[index] = {
        homes = { shell = require('aineo.shell').new(), run = require('aineo.run').new() },
      }
    end
  ]])
end

local T = MiniTest.new_set({
  hooks = { pre_case = restart_with_two_tabs, post_once = stop_the_child },
})

--- Starts the shell of the terminal pane of the stand-in tab `tab`, waits
--- until it has printed its three rows, and returns its terminal.
---
---@param tab integer
---@return integer buffer
local function start_terminal(tab)
  local buffer =
    child.lua_get([[_G.tabs[...].homes.shell.start({ cwd = vim.fn.getcwd() })]], { tab })
  entry_shell.shows(child, buffer, 'gamma')
  return buffer
end

--- Starts an interactive shell in the run pane of the stand-in tab `tab`,
--- waits until it has printed its three rows, and returns its terminal.
---
---@param tab integer
---@return integer buffer
local function start_run_shell(tab)
  local buffer = child.lua_get(
    [[_G.tabs[...].homes.run.start_shell({
      cwd = vim.fn.getcwd(),
      env = require('aineo.shell').child_environment(),
      shell = require('aineo.shell').shell_command(),
    })]],
    { tab }
  )
  entry_shell.shows(child, buffer, 'gamma')
  return buffer
end

--- Shares the terminal `buffer` with Claude, as the user does.
---
---@param buffer integer
local function share(buffer)
  child.lua([[require('aineo.entry.shared_terminals').share(...)]], { buffer })
end

--- The words for the agent that tell what was read, no error.
---
---@param lines string[]
---@return { text: string, is_error: boolean }
local function read_answer(lines)
  return { text = table.concat(lines, '\n'), is_error = false }
end

--- Calls the read tool `tool` with `arguments` as the stand-in tab `tab`'s
--- Claude Code does, reading buffers allowed unless `read_buffers` is false,
--- and returns the words it answers and whether they are an error.
---
---@param tab integer
---@param tool string
---@param arguments table
---@param read_buffers? boolean
---@return { text: string, is_error: boolean }
local function call(tab, tool, arguments, read_buffers)
  return child.lua_get(
    [[require('aineo.entry.read_tools').call(
      _G.tabs[...],
      { tool = select(2, ...), arguments = select(3, ...) },
      { read_buffers = select(4, ...) }
    )]],
    { tab, tool, arguments, read_buffers ~= false }
  )
end

T['terminal_output'] = MiniTest.new_set()

T['terminal_output']['refuses the terminal pane’s shell the user has not shared, reading nothing of it'] = function()
  start_terminal(1)

  local answer = call(1, 'terminal_output', { terminal = 'terminal' })

  eq(answer, {
    text = 'the terminal "terminal" is not shared with you, so nothing of it was read.'
      .. ' Ask the user to share it: in that terminal, in Normal mode, the user presses S,'
      .. ' or runs :Aineo terminal share.',
    is_error = true,
  })
end

T['terminal_output']['with no terminal shared names the terminals and how the user shares one, reading nothing'] = function()
  start_terminal(1)

  local answer = call(1, 'terminal_output', {})

  eq(answer, {
    text = 'no terminal of this tab is shared with you, so nothing was read (terminals: terminal).'
      .. ' Ask the user to share the one to read: in that terminal, in Normal mode,'
      .. ' the user presses S, or runs :Aineo terminal share.',
    is_error = true,
  })
end

T['terminal_output']['reads the shared terminal: the last lines, numbered, under a header giving the total'] = function()
  share(start_terminal(1))

  local answer = call(1, 'terminal_output', { last = 2 })

  eq(
    answer,
    read_answer({
      'terminal: running; 3 lines in total',
      '(1 earlier matching line left out)',
      '2: beta',
      '3: gamma',
    })
  )
end

T['terminal_output']['reads what its arguments ask for'] = MiniTest.new_set({
  parametrize = {
    { { pattern = 'mm' }, { 'terminal: running; 3 lines in total', '3: gamma' } },
    {
      { pattern = 'ALPHA', ignore_case = false },
      { 'terminal: running; 3 lines in total', '(no matching lines)' },
    },
    { { pattern = 'ALPHA' }, { 'terminal: running; 3 lines in total', '1: alpha' } },
    { { after_line = 1 }, { 'terminal: running; 3 lines in total', '2: beta', '3: gamma' } },
    {
      { pattern = 'a$', after_line = 1, last = 1 },
      { 'terminal: running; 3 lines in total', '(1 earlier matching line left out)', '3: gamma' },
    },
  },
})

T['terminal_output']['reads what its arguments ask for']['given'] = function(arguments, lines)
  share(start_terminal(1))

  local answer = call(1, 'terminal_output', arguments)

  eq(answer, read_answer(lines))
end

T['terminal_output']['read again after the total it gave, reads only what the terminal printed since'] = function()
  local buffer = start_terminal(1)
  share(buffer)
  local first = call(1, 'terminal_output', {})
  entry_shell.type_into(child, buffer, 'delta')
  entry_shell.shows(child, buffer, 'said delta')

  local second = call(1, 'terminal_output', { after_line = 3 })

  eq(first.text:match('^[^\n]*'), 'terminal: running; 3 lines in total')
  eq(second, read_answer({ 'terminal: running; 4 lines in total', '4: said delta' }))
end

T['terminal_output']['with several terminals shared names them and reads none'] = function()
  share(start_terminal(1))
  share(start_run_shell(1))

  local answer = call(1, 'terminal_output', {})

  eq(answer, {
    text = 'several terminals of this tab are shared with you (terminal, shell), so nothing was read:'
      .. ' pass `terminal` with the name of the one to read.',
    is_error = true,
  })
end

T['terminal_output']['reads the shared terminal its name picks, of several shared'] = function()
  share(start_terminal(1))
  local run_shell = start_run_shell(1)
  share(run_shell)
  entry_shell.type_into(child, run_shell, 'in the run pane')
  entry_shell.shows(child, run_shell, 'said in the run pane')

  local answer = call(1, 'terminal_output', { terminal = 'shell', pattern = 'said' })

  eq(answer, read_answer({ 'shell: running; 4 lines in total', '4: said in the run pane' }))
end

T['terminal_output']['names the terminals there are when no terminal has the name it is given'] = function()
  share(start_terminal(1))
  start_run_shell(1)

  local answer = call(1, 'terminal_output', { terminal = 'shell-2' })

  eq(answer, {
    text = 'no terminal of this tab is called "shell-2", so nothing was read'
      .. ' (terminals: terminal, shell; shared: terminal).',
    is_error = true,
  })
end

T['terminal_output']['never reads a terminal another tab shared'] = function()
  start_terminal(1)
  share(start_terminal(2))

  local answer = call(1, 'terminal_output', {})

  eq(answer.is_error, true)
  eq(vim.startswith(answer.text, 'no terminal of this tab is shared with you'), true)
end

T['terminal_output']['refuses again a terminal the user stopped sharing'] = function()
  local buffer = start_terminal(1)
  share(buffer)
  call(1, 'terminal_output', {})

  child.lua([[require('aineo.entry.shared_terminals').unshare(...)]], { buffer })

  local answer = call(1, 'terminal_output', {})
  eq(answer.is_error, true)
  eq(vim.startswith(answer.text, 'no terminal of this tab is shared with you'), true)
end

T['terminal_output']['answers a pattern that is no regex with the error, reading nothing'] = function()
  share(start_terminal(1))

  local answer = call(1, 'terminal_output', { pattern = '(' })

  eq(answer.is_error, true)
  eq(answer.text:find('alpha', 1, true), nil)
end

--- Makes a folder of its own holding `a.txt`, its five lines `one` to
--- `five`, and `b.txt`, its line `bee`, opens both in the child, `a.txt` in
--- its first buffer, and changes `b.txt` without writing it; returns the
--- names the child gives the two buffers, their full paths.
---
---@return string a the name of `a.txt`'s buffer
---@return string b the name of `b.txt`'s buffer
local function open_two_files()
  local folder = vim.fn.tempname()
  vim.fn.mkdir(folder, 'p')
  local a, b = vim.fs.joinpath(folder, 'a.txt'), vim.fs.joinpath(folder, 'b.txt')
  vim.fn.writefile({ 'one', 'two', 'three', 'four', 'five' }, a)
  vim.fn.writefile({ 'bee' }, b)
  child.cmd('edit ' .. vim.fn.fnameescape(a))
  child.cmd('edit ' .. vim.fn.fnameescape(b))
  child.api.nvim_buf_set_lines(0, 0, -1, false, { 'bee, changed' })
  child.cmd('buffer 1')
  return child.api.nvim_buf_get_name(1), child.api.nvim_buf_get_name(2)
end

T['buffers'] = MiniTest.new_set()

T['buffers']['lists each open buffer, its number, kind and name, and whether it has unsaved edits'] = function()
  local a, b = open_two_files()
  child.cmd('enew')
  child.cmd('help')
  local help = child.api.nvim_buf_get_name(0)

  local answer = call(1, 'buffers', {})

  eq(
    answer,
    read_answer({
      'buffers open: 4',
      '1 file ' .. a,
      '2 file ' .. b .. ' (unsaved edits)',
      '3 scratch [No Name]',
      '4 help ' .. help,
    })
  )
end

T['buffers']['leaves aineo’s own buffers out, even listed'] = function()
  local a = open_two_files()
  child.lua([[vim.api.nvim_buf_set_name(vim.api.nvim_create_buf(true, true), 'aineo://stand-in')]])

  local answer = call(1, 'buffers', {})

  eq(answer.text:find('aineo://', 1, true), nil)
  eq(vim.split(answer.text, '\n')[2], '1 file ' .. a)
end

T['buffers']['lists a quickfix list a window shows, and no help buffer that none shows'] = function()
  open_two_files()
  child.cmd('help')
  child.cmd('helpclose')
  child.cmd('copen')

  local answer = call(1, 'buffers', {})

  eq(vim.list_slice(vim.split(answer.text, '\n'), 4), { '4 quickfix [No Name]' })
end

T['buffers']['lists the tab’s shared terminal with the name terminal_output reads it by, and a terminal of the user’s as not shared'] = function()
  local shared = start_terminal(1)
  share(shared)
  start_run_shell(1)
  child.cmd('terminal')

  local answer = call(1, 'buffers', {})

  eq(
    answer,
    read_answer({
      'buffers open: 2',
      ('1 terminal %s (not shared)'):format(child.api.nvim_buf_get_name(1)),
      ('%d terminal %s (shared: terminal_output reads it as "terminal")'):format(
        shared,
        child.api.nvim_buf_get_name(shared)
      ),
    })
  )
end

T['buffer_read'] = MiniTest.new_set()

T['buffer_read']['reads the lines of a range, numbered, under a header giving the buffer and its line count'] = function()
  local a = open_two_files()

  local answer = call(1, 'buffer_read', { number = 1, from = 2, to = 3 })

  eq(answer, read_answer({ a .. ' (buffer 1, file): 5 lines in total', '2: two', '3: three' }))
end

T['buffer_read']['reads a buffer by its name, its full path'] = function()
  local a = open_two_files()

  local answer = call(1, 'buffer_read', { name = a, from = 5 })

  eq(answer, read_answer({ a .. ' (buffer 1, file): 5 lines in total', '5: five' }))
end

T['buffer_read']['reads a buffer by its path from the editor’s working directory'] = function()
  local a = open_two_files()
  child.cmd('cd ' .. vim.fn.fnameescape(vim.fs.dirname(a)))

  local answer = call(1, 'buffer_read', { name = 'a.txt', to = 1 })

  eq(answer, read_answer({ a .. ' (buffer 1, file): 5 lines in total', '1: one' }))
end

T['buffer_read']['reads the buffer as it is now, its unsaved edits included, and says it has some'] = function()
  local _, b = open_two_files()

  local answer = call(1, 'buffer_read', { number = 2 })

  eq(
    answer,
    read_answer({ b .. ' (buffer 2, file, unsaved edits): 1 line in total', '1: bee, changed' })
  )
end

T['buffer_read']['reads the lines a pattern matches, as terminal_output does'] = MiniTest.new_set({
  parametrize = {
    { { pattern = 'O' }, { '1: one', '2: two', '--', '4: four' } },
    { { pattern = 'o', last = 1 }, { '(2 earlier matching lines left out)', '4: four' } },
    { { pattern = 'o', after_line = 1 }, { '2: two', '--', '4: four' } },
    { { pattern = 'O', ignore_case = false }, { '(no matching lines)' } },
    { { last = 2 }, { '(3 earlier matching lines left out)', '4: four', '5: five' } },
  },
})

T['buffer_read']['reads the lines a pattern matches, as terminal_output does']['given'] = function(
  arguments,
  lines
)
  local a = open_two_files()

  local answer = call(1, 'buffer_read', vim.tbl_extend('force', { number = 1 }, arguments))

  eq(answer, read_answer(vim.list_extend({ a .. ' (buffer 1, file): 5 lines in total' }, lines)))
end

T['buffer_read']['answers a pattern that is no regex with the error, reading nothing'] = function()
  open_two_files()

  local answer = call(1, 'buffer_read', { number = 1, pattern = '(' })

  eq(answer.is_error, true)
  eq(answer.text:find('one', 1, true), nil)
end

--- Opens in the child a scratch buffer, listed, holding `lines`, and
--- returns its number.
---
---@param lines string[]
---@return integer buffer
local function open_scratch(lines)
  return child.lua_get(
    [[(function(lines)
      local buffer = vim.api.nvim_create_buf(true, true)
      vim.api.nvim_buf_set_lines(buffer, 0, -1, false, lines)
      return buffer
    end)(...)]],
    { lines }
  )
end

T['buffer_read']['reads at most 400 lines, and says where it was cut'] = function()
  local buffer = open_scratch(vim.tbl_map(tostring, vim.fn.range(1, 450)))

  local text = call(1, 'buffer_read', { number = buffer }).text

  local lines = vim.split(text, '\n')
  eq(#lines, 402)
  eq(lines[401], '400: 400')
  eq(lines[402], '(cut: an answer holds at most 400 lines and 32768 bytes; read on after line 400)')
end

T['buffer_read']['reads at most 32768 bytes of text, and says where it was cut'] = function()
  local long = ('x'):rep(20000)
  local buffer = open_scratch({ long, long, long })

  local text = call(1, 'buffer_read', { number = buffer, pattern = 'x' }).text

  eq(vim.split(text, '\n'), {
    ('[No Name] (buffer %d, scratch): 3 lines in total'):format(buffer),
    '1: ' .. long,
    '(cut: an answer holds at most 400 lines and 32768 bytes; read on after line 1)',
  })
end

T['buffer_read']['cuts a line longer than 32768 bytes to its first 32768, and says so'] = function()
  local buffer = open_scratch({ ('y'):rep(40000), 'short' })

  local text = call(1, 'buffer_read', { number = buffer }).text

  eq(vim.split(text, '\n'), {
    ('[No Name] (buffer %d, scratch): 2 lines in total'):format(buffer),
    '1: ' .. ('y'):rep(32768),
    '(cut: an answer holds at most 400 lines and 32768 bytes; line 1 is read in part, the rest after it)',
  })
end

T['buffer_read']['cuts a long line between characters, never inside one'] = function()
  local buffer = open_scratch({ ('\226\130\172'):rep(20000) })

  local text = call(1, 'buffer_read', { number = buffer }).text

  eq(vim.split(text, '\n')[2], '1: ' .. ('\226\130\172'):rep(10922))
end

T['buffer_read']['refuses the terminal pane’s shell the user has not shared, pointing to terminal_output'] = function()
  local buffer = start_terminal(1)

  local answer = call(1, 'buffer_read', { number = buffer })

  eq(answer, {
    text = ('buffer %d is a terminal the user has not shared with you, so nothing of it was read;'):format(
      buffer
    ) .. ' once the user shares it, read it with terminal_output',
    is_error = true,
  })
end

T['buffer_read']['refuses a terminal of the user’s own, which is listed, reading nothing of it'] = function()
  child.cmd('terminal')
  local buffer = child.api.nvim_get_current_buf()
  entry_shell.shows(child, buffer, 'gamma')

  local answer = call(1, 'buffer_read', { number = buffer })

  eq(answer.is_error, true)
  eq(answer.text:find('alpha', 1, true), nil)
  eq(answer.text:find('terminal_output', 1, true) ~= nil, true)
end

T['buffer_read']['reads the terminal of the tab the user shared, without the empty rows that pad its screen'] = function()
  local buffer = start_terminal(1)
  share(buffer)

  local answer = call(1, 'buffer_read', { number = buffer, from = 3 })

  eq(
    answer,
    read_answer({
      ('%s (buffer %d, terminal): 3 lines in total'):format(
        child.api.nvim_buf_get_name(buffer),
        buffer
      ),
      '3: gamma',
    })
  )
end

T['buffer_read']['says a listed buffer was never loaded, rather than read it as empty'] = function()
  local _, b = open_two_files()
  child.cmd('bwipeout! 2')
  child.cmd('badd ' .. vim.fn.fnameescape(b))
  local number = child.fn.bufnr(b)

  local answer = call(1, 'buffer_read', { number = number })

  eq(answer, {
    text = ('buffer %d is listed but not loaded: the editor has not read its file, so nothing was read'):format(
      number
    ),
    is_error = true,
  })
end

T['with reading buffers turned off'] = MiniTest.new_set({
  parametrize = { { 'buffers', {} }, { 'buffer_read', { number = 1 } } },
})

T['with reading buffers turned off']['the buffer tools read nothing, and say why'] = function(
  tool,
  arguments
)
  open_two_files()

  local answer = call(1, tool, arguments, false)

  eq(answer, {
    text = 'the user turned reading buffers off (mcp.read_buffers is false), so nothing was read',
    is_error = true,
  })
end

T['buffer_read']['refuses a buffer number that is none of the buffers listed'] = function()
  open_two_files()

  local answer = call(1, 'buffer_read', { number = 99 })

  eq(answer, {
    text = 'buffer 99 is none of the buffers `buffers` lists, so nothing was read',
    is_error = true,
  })
end

T['buffer_read']['refuses aineo’s own buffers, reading nothing of them'] = function()
  local own = child.lua_get([[(function()
    local buffer = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_name(buffer, 'aineo://stand-in')
    vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'kept by aineo' })
    return buffer
  end)()]])

  local answer = call(1, 'buffer_read', { number = own })

  eq(answer.is_error, true)
  eq(answer.text:find('kept by aineo', 1, true), nil)
end

T['buffer_read']['refuses a name no buffer listed has'] = function()
  open_two_files()

  local answer = call(1, 'buffer_read', { name = 'c.txt' })

  eq(answer, {
    text = 'no buffer `buffers` lists is called "c.txt", so nothing was read',
    is_error = true,
  })
end

return T
