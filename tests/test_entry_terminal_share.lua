local MiniTest = require('mini.test')
local claude_session = dofile('tests/helpers/claude_session.lua')
local entry = dofile('tests/helpers/entry.lua')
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

--- Stops the child, once the fake Claude Code and the shells it runs have
--- ended by a hangup (`END_TERMINALS`).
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
      child.o.shell = entry_shell.PRINTING_SHELL
    end,
    post_once = stop_the_child,
  },
})

--- Opens the layout in the child with aineo running the fake `claude` in its
--- `ready` mode under `name`, waits until Claude Code has launched and the
--- tab has made the editor's handlers, and returns the start token its hooks
--- carry.
---
---@param name string the case's own name for its files, starting `terminal-share-`
---@param settings? table more of `vim.g.aineo`
---@return string token
local function open_layout(name, settings)
  local fake = claude_session.fake(name, 'ready')
  entry.use_fake(child, fake, settings)
  child.cmd('Aineo open')
  claude_session.wait_for_start(fake)
  vim.wait(entry_shell.PATIENCE_MS, function()
    return child.lua_get([[(pcall(vim.api.nvim_get_autocmds, { group = 'aineo.editors' }))]])
  end, 20)
  return claude_session.start_token(fake, 1)
end

--- Shows the terminal pane by `\pt`, waits until its shell has printed its
--- rows, leaves Terminal mode for Normal mode, and returns the shell's
--- terminal.
---
---@return integer buffer
local function show_terminal_in_normal_mode()
  entry.press(child, '\\pt')
  local buffer = entry_shell.first_tab_buffer(child)
  entry_shell.shows(child, buffer, 'gamma')
  child.type_keys('<C-\\><C-n>')
  return buffer
end

--- What the winbar of each window that shows `buffer` draws, in the child.
---
---@param buffer integer
---@return string[]
local function winbars_of(buffer)
  return child.lua_get(
    [[vim.tbl_map(function(window)
      return vim.api.nvim_eval_statusline(vim.wo[window].winbar, { winid = window, use_winbar = true }).str
    end, vim.fn.win_findbuf(...))]],
    { buffer }
  )
end

T['S in the terminal pane'] = MiniTest.new_set()

T['S in the terminal pane']['shares its shell with Claude, which its window’s winbar shows'] = function()
  open_layout('terminal-share-key')
  local buffer = show_terminal_in_normal_mode()

  child.type_keys('S')

  eq(child.lua_get([[require('aineo.entry.shared_terminals').is_shared(...)]], { buffer }), true)
  eq(winbars_of(buffer), { 'shared with Claude' })
end

--- The right-hand side of the Normal-mode mapping of `S` in `buffer`, `''`
--- when it has none, in the child.
---
---@param buffer integer
---@return string
local function s_mapping_in(buffer)
  return child.lua_get(
    [[vim.api.nvim_buf_call(..., function()
      return vim.fn.maparg('S', 'n')
    end)]],
    { buffer }
  )
end

T['S is mapped'] = MiniTest.new_set()

T['S is mapped']['in the terminal pane’s shell and in a run pane shell, and in no other buffer'] = function()
  open_layout('terminal-share-mapped')
  local pane_shell = show_terminal_in_normal_mode()
  entry.press(child, '\\X')
  local run_shell = child.lua_get([[vim.api.nvim_get_current_buf()]])
  local report = child.fn.bufnr('aineo://report')

  local mappings = { s_mapping_in(pane_shell), s_mapping_in(run_shell), s_mapping_in(report) }

  eq(mappings, {
    '<Plug>(aineo-terminal-share-toggle)',
    '<Plug>(aineo-terminal-share-toggle)',
    '',
  })
end

T['S in the terminal pane']['pressed again stops sharing it, and the winbar goes'] = function()
  open_layout('terminal-share-key-again')
  local buffer = show_terminal_in_normal_mode()
  child.type_keys('S')

  child.type_keys('S')

  eq(child.lua_get([[require('aineo.entry.shared_terminals').is_shared(...)]], { buffer }), false)
  eq(
    child.lua_get(
      [[vim.tbl_map(function(window)
    return vim.wo[window].winbar
  end, vim.fn.win_findbuf(...))]],
      { buffer }
    ),
    { '' }
  )
end

T['S in the terminal pane']['leaves the badge on the shell when the terminal pane is shown again, and on no other pane'] = function()
  open_layout('terminal-share-shown-again')
  local buffer = show_terminal_in_normal_mode()
  child.type_keys('S')
  entry.press(child, '\\pa')
  local report_winbar = child.lua_get([[vim.wo[vim.fn.bufwinid('aineo://report')].winbar]])

  entry.press(child, '\\pt')

  eq(report_winbar, '')
  eq(winbars_of(buffer), { 'shared with Claude' })
end

T['S in the terminal pane']['leaves the badge on the shell alone, not on a buffer shown after it in its window'] = function()
  open_layout('terminal-share-next-buffer')
  local buffer = show_terminal_in_normal_mode()
  child.type_keys('S')
  local window = child.lua_get([[vim.api.nvim_get_current_win()]])

  child.lua([[vim.api.nvim_win_set_buf(..., vim.api.nvim_create_buf(true, true))]], { window })

  eq(
    child.lua_get(
      [[{ vim.wo[...].winbar, vim.fn.win_findbuf(select(2, ...)) }]],
      { window, buffer }
    ),
    { '', {} }
  )
end

T['S in the terminal pane']['leaves the badge on the shell in any window that shows it later'] = function()
  open_layout('terminal-share-other-window')
  local buffer = show_terminal_in_normal_mode()
  child.type_keys('S')
  entry.press(child, '\\pa')

  child.lua(
    [[
    vim.cmd('tabnew')
    vim.api.nvim_win_set_buf(0, ...)
  ]],
    { buffer }
  )

  eq(winbars_of(buffer), { 'shared with Claude' })
end

--- Whether the terminal `buffer` is shared with Claude, in the child.
---
---@param buffer integer
---@return boolean
local function is_shared(buffer)
  return child.lua_get([[require('aineo.entry.shared_terminals').is_shared(...)]], { buffer })
end

T['the commands'] = MiniTest.new_set()

T['the commands'][':Aineo terminal share shares the current shell terminal, and :Aineo terminal unshare stops'] = function()
  open_layout('terminal-share-commands')
  local buffer = show_terminal_in_normal_mode()

  entry.command(child, 'Aineo terminal share')
  local shared = is_shared(buffer)
  entry.command(child, 'Aineo terminal unshare')

  eq({ shared, is_shared(buffer), entry.messages(child) }, { true, false, {} })
end

T['the commands']['their <Plug> mappings share and stop sharing the current shell terminal'] = function()
  open_layout('terminal-share-plugs')
  local buffer = show_terminal_in_normal_mode()

  entry.press(child, '<Plug>(aineo-terminal-share)')
  local shared = is_shared(buffer)
  entry.press(child, '<Plug>(aineo-terminal-unshare)')

  eq({ shared, is_shared(buffer) }, { true, false })
end

T['the commands']['in a buffer that is no shell terminal of aineo’s share nothing, and say which can be'] =
  MiniTest.new_set({ parametrize = { { '\\r' }, { '\\c' } } })

T['the commands']['in a buffer that is no shell terminal of aineo’s share nothing, and say which can be']['in the buffer'] = function(
  key
)
  open_layout('terminal-share-elsewhere')
  entry.press(child, key)

  entry.command(child, 'Aineo terminal share')

  eq(child.lua_get([[vim.b.aineo_shared_with_claude]]), vim.NIL)
  eq(entry.messages(child), {
    {
      message = 'aineo: only the shell of the terminal pane and the run pane’s interactive shells'
        .. ' can be shared with Claude',
      level = vim.log.levels.WARN,
    },
  })
end

T['S in a shell of the run pane'] = MiniTest.new_set()

T['S in a shell of the run pane']['shares it, which its window’s winbar says after the title'] = function()
  open_layout('terminal-share-run-shell')
  entry.press(child, '\\X')
  local buffer = child.lua_get([[vim.api.nvim_get_current_buf()]])
  entry_shell.shows(child, buffer, 'gamma')
  child.type_keys('<C-\\><C-n>')

  child.type_keys('S')

  eq(is_shared(buffer), true)
  eq(winbars_of(buffer), { 'shell — running — shared with Claude' })
end

--- Offers the child's MCP home a call of the read tool `tool`, as the relay
--- of the Claude Code with the start token `token` does, and returns what
--- the editor answers.
---
---@param token string
---@param tool string
---@param arguments table
---@return { text: string, is_error: boolean }|false
local function call(token, tool, arguments)
  return child.lua_get(
    [[require('aineo.mcp').receive_run_call({ tool = (...), arguments = select(2, ...) }, select(3, ...))]],
    { tool, arguments, token }
  )
end

T['a call from the tab’s Claude Code'] = MiniTest.new_set()

T['a call from the tab’s Claude Code']['of terminal_output reads the terminal once the user shared it, and not before'] = function()
  local token = open_layout('terminal-share-call')
  show_terminal_in_normal_mode()
  local before = call(token, 'terminal_output', { terminal = 'terminal' })

  child.type_keys('S')

  eq(before.is_error, true)
  eq(call(token, 'terminal_output', { last = 1 }), {
    text = 'terminal: running; 3 lines in total\n(2 earlier matching lines left out)\n3: gamma',
    is_error = false,
  })
end

T['a call from the tab’s Claude Code']['of a buffer tool reads nothing while mcp.read_buffers is false'] = function()
  local token = open_layout('terminal-share-no-buffers', { mcp = { read_buffers = false } })

  local answer = call(token, 'buffers', {})

  eq(answer, {
    text = 'the user turned reading buffers off (mcp.read_buffers is false), so nothing was read',
    is_error = true,
  })
end

return T
