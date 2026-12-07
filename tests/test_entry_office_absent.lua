local MiniTest = require('mini.test')
local claude_session = dofile('tests/helpers/claude_session.lua')
local entry = dofile('tests/helpers/entry.lua')
local health = dofile('tests/helpers/health.lua')
local office_absent = dofile('tests/helpers/office_absent.lua')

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
      office_absent.hide(child)
    end,
    post_once = stop_the_child,
  },
})

--- What the child told the user when the office is not installed: that line
--- alone, as a warning.
local TOLD_NOT_INSTALLED =
  { { message = office_absent.NOT_INSTALLED, level = vim.log.levels.WARN } }

--- Opens the layout in the child with aineo running the fake `claude` in its
--- `ready` mode under `name`, and waits until Claude Code is ready.
---
---@param name string the case's own name for its files, starting `absent-`
local function open_layout(name)
  entry.use_fake(child, claude_session.fake(name, 'ready'))
  child.cmd('Aineo open')
  claude_session.wait_for_status(child, 'ready')
end

--- The number of floating windows the child shows, such as an office's.
local FLOATING_WINDOWS = [[#vim.tbl_filter(function(window)
  return vim.api.nvim_win_get_config(window).relative ~= ''
end, vim.api.nvim_list_wins())]]

T['with the office not installed'] = MiniTest.new_set()

T['with the office not installed']['each word of :Aineo office that needs no tab tells the one line and does nothing else'] =
  MiniTest.new_set({
    parametrize = {
      { 'Aineo office check' },
      { 'Aineo office check default' },
      { 'Aineo office states' },
      { 'Aineo office states default' },
      { 'Aineo office new mine' },
      { 'Aineo office pack' },
      { 'Aineo office pack default' },
    },
  })

T['with the office not installed']['each word of :Aineo office that needs no tab tells the one line and does nothing else']['word'] = function(
  command
)
  entry.command(child, command)

  eq(entry.messages(child), TOLD_NOT_INSTALLED)
  eq(child.lua_get('#vim.api.nvim_list_wins()'), 1)
end

T['with the office not installed']['each word of :Aineo office that shows the office tells the one line, and none shows'] =
  MiniTest.new_set({
    parametrize = {
      { 'Aineo office' },
      { 'Aineo office preview' },
      { 'Aineo office preview default' },
      { 'Aineo office reset' },
    },
  })

T['with the office not installed']['each word of :Aineo office that shows the office tells the one line, and none shows']['word'] = function(
  command
)
  open_layout('absent-shows')
  child.lua('_G.entry_test_messages = {}')

  entry.command(child, command)

  eq(entry.messages(child), TOLD_NOT_INSTALLED)
  eq(child.lua_get(FLOATING_WINDOWS), 0)
end

T['with the office not installed']['opening the layout says nothing of the office'] = function()
  open_layout('absent-opens')

  eq(entry.messages(child), {})
end

T['with the office not installed']['completes no pack name'] = function()
  eq(child.fn.getcompletion('Aineo office check ', 'cmdline'), {})
end

T['with the office not installed']['takes office settings without a word'] = function()
  child.lua([[require('aineo').setup({ office = { pack = 'x', idle_ms = 'soon' } })]])

  entry.command(child, 'Aineo office pack')

  eq(entry.messages(child), TOLD_NOT_INSTALLED)
end

T['with the office not installed']['the health check says so, and that the office settings given are read by nothing'] = function()
  child.lua([[require('aineo').setup({ office = { pack = 'x' } })]])

  local report = health.report(child)

  eq(health.section(report, 'Office plugin'), {
    '- the office is a plugin of its own, aineo-office, and it is not installed: :help |aineo-office|',
    '- ⚠️ WARNING the configuration gives office settings (office), but aineo-office is not installed, so nothing reads them: :help |aineo-office|',
  })
  eq(health.section(report, 'Office'), {})
end

return T
