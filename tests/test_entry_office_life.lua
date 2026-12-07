local MiniTest = require('mini.test')
local claude_session = dofile('tests/helpers/claude_session.lua')
local entry = dofile('tests/helpers/entry.lua')
local entry_tabs = dofile('tests/helpers/entry_tabs.lua')
local fake_transcript = dofile('tests/helpers/fake_transcript.lua')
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
      child.o.termguicolors = true
    end,
    post_once = stop_the_child,
  },
})

--- How long a wait for something that should happen may last, in milliseconds.
local PATIENCE_MS = 4000

--- Opens the layout in the child with aineo running the fake `claude` in its
--- `ready` mode under `name`, and waits until Claude Code is ready.
---
---@param name string the case's own name for its files, starting `office-`
---@param settings? table more of `vim.g.aineo`
local function open_layout(name, settings)
  entry_tabs.use_own_state(child, name)
  entry.use_fake(child, claude_session.fake(name, 'ready'), settings)
  child.cmd('Aineo open')
  claude_session.wait_for_status(child, 'ready')
end

--- Delivers the report `{ status, summary }` of the session the child's tab
--- runs, as the report relay does for the Claude Code with the tab's start
--- token.
---
---@param status string
---@param summary string
local function deliver_report(status, summary)
  child.lua(
    [[
      local claude = require('aineo.claude')
      require('aineo.report').receive_session_report(
        { status = ..., summary = select(2, ...), task = 'Tag the release' },
        claude.session_id(),
        { start_token = claude.start_token() }
      )
    ]],
    { status, summary }
  )
end

--- The recorded turn, whose first five lines end with a call that runs.
local RECORDED_TURN = fake_transcript.lines_of('turn-with-a-command-2.1.308.jsonl')

T['the office of a tab'] = MiniTest.new_set()

T['the office of a tab']['is made as the tab opens, with the settings of the configuration'] = function()
  office_stub.install(child)

  open_layout('office-life-made', { office = { idle_ms = 9000 } })

  eq(office_stub.told(child).made, 1)
  eq(office_stub.told(child).settings.idle_ms, 9000)
end

T['the office of a tab']['counts 180000 milliseconds of idleness unless the configuration says otherwise'] = function()
  office_stub.install(child)

  open_layout('office-life-default')

  eq(office_stub.told(child).settings.idle_ms, 180000)
end

T['the office of a tab']['counts no idleness when the configuration says false'] = function()
  office_stub.install(child)

  open_layout('office-life-off', { office = { idle_ms = false } })

  eq(office_stub.told(child).settings.idle_ms, false)
end

T['the office of a tab']['is let go when the tab closes'] = function()
  office_stub.install(child)
  open_layout('office-life-closing')
  child.cmd('Aineo tab new')
  eq(office_stub.told(child).made, 2)

  child.cmd('Aineo tab close')

  eq(office_stub.told(child).let_go, 1)
end

--- The session the child's tab runs.
---
---@return string
local function tab_session()
  return child.lua_get([[require('aineo.claude').session_id()]])
end

--- Writes `lines` as the transcript of `session`, where Claude Code keeps it.
---
---@param session string
---@param lines string[]
local function write_transcript_of(session, lines)
  local directory = child.lua_get([[vim.env.CLAUDE_CONFIG_DIR]])
  local path = vim.fs.joinpath(directory, 'projects', 'office-life', session .. '.jsonl')
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  fake_transcript.append(path, lines)
  return path
end

--- Tells the child's Claude home, as the hook relay does when the session
--- Claude Code runs switches to `new` (a `/resume`, say): the `SessionEnd`
--- of the session followed, then the `SessionStart` of `new`, the tab's own
--- start token with both.
---
---@param new string
local function switch_session_to(new)
  child.lua(
    [[
      local claude = require('aineo.claude')
      local left, new = ...
      claude.receive_session_event('SessionEnd', left, 'resume', claude.start_token(), 1, nil, nil)
      claude.receive_session_event('SessionStart', new, 'resume', claude.start_token(), 2, nil, nil)
    ]],
    { tab_session(), new }
  )
  vim.wait(PATIENCE_MS, function()
    return tab_session() == new
  end, 20)
end

--- A session of the form Claude Code gives that a case's tab switches to,
--- one for each case: the session a start last followed is kept for the
--- folder, and the cases share the folder's state.
---
---@param number integer the case's own number
---@return string
local function session_numbered(number)
  return ('9a1c2b3d-4e5f-4a6b-8c7d-0e1f2a3b%04d'):format(number)
end

T['a switch of the tab’s session'] = MiniTest.new_set()

T['a switch of the tab’s session']['has the tab hand the office the new session’s transcript'] = function()
  local switched_to = session_numbered(1)
  office_stub.install(child)
  open_layout('office-life-switch')
  local path = write_transcript_of(switched_to, vim.list_slice(RECORDED_TURN, 1, 5))

  switch_session_to(switched_to)

  eq(office_stub.transcript_asked(child), path)
end

--- The folder Claude Code names after `working_directory`: every character
--- of its path but a letter or a digit becomes a dash.
---
---@param working_directory string
---@return string
local function folder_named_after(working_directory)
  return (vim.fn.substitute(working_directory, '[^[:alnum:]]', '-', 'g'))
end

--- The path of the transcript of `session` in the folder `folder` of the
--- child's Claude Code projects.
---
---@param folder string
---@param session string
---@return string
local function projects_path(folder, session)
  local directory = child.lua_get([[vim.env.CLAUDE_CONFIG_DIR]])
  return vim.fs.joinpath(directory, 'projects', folder, session .. '.jsonl')
end

--- Removes the transcripts earlier cases wrote under the child's Claude
--- configuration directory: the fake Claude Code names its session the same
--- in every case, so an earlier case's file is this session's.
local function forget_earlier_transcripts()
  local directory = child.lua_get([[vim.env.CLAUDE_CONFIG_DIR]])
  vim.fn.delete(vim.fs.joinpath(directory, 'projects'), 'rf')
end

T['the transcript the tab hands the office'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      office_stub.install(child)
    end,
  },
})

T['the transcript the tab hands the office']['is in the folder named after the working directory while none exists'] = function()
  open_layout('office-life-folder')
  forget_earlier_transcripts()

  eq(
    office_stub.transcript_asked(child),
    projects_path(folder_named_after(child.lua_get([[vim.fn.getcwd()]])), tab_session())
  )
end

T['the transcript the tab hands the office']['is the session’s file that exists in any folder, not the path the folder rule names'] = function()
  open_layout('office-life-existing')
  forget_earlier_transcripts()
  local existing = projects_path('elsewhere', tab_session())
  fake_transcript.append(existing, RECORDED_TURN)

  eq(office_stub.transcript_asked(child), existing)
end

T['the transcript the tab hands the office']['is not a named pipe named as the session’s file elsewhere'] = function()
  open_layout('office-life-pipe')
  forget_earlier_transcripts()
  local pipe = projects_path('any-folder', tab_session())
  vim.fn.mkdir(vim.fs.dirname(pipe), 'p')
  vim.system({ 'mkfifo', pipe }):wait()

  eq(
    office_stub.transcript_asked(child),
    projects_path(folder_named_after(child.lua_get([[vim.fn.getcwd()]])), tab_session())
  )
end

T['the transcript the tab hands the office']['names the session’s folder with a dash for each character, not each byte'] = function()
  open_layout('office-life-folder-rule')
  forget_earlier_transcripts()

  child.lua([[require('aineo.entry.places').kept_places().working_directory = '/tmp/joão x']])

  eq(office_stub.transcript_asked(child), projects_path('-tmp-jo-o-x', tab_session()))
end

T['the transcript the tab hands the office']['is none for a session id with a path in it'] = function()
  open_layout('office-life-traversal')
  forget_earlier_transcripts()

  child.lua([[
    local tab = {
      homes = { layout = { right_column_area = require('aineo.layout').right_column_area } },
      session_id = function()
        return '../escape'
      end,
      panes_session = function()
        return nil
      end,
    }
    require('aineo.entry.office').show(tab)
  ]])

  eq(office_stub.transcript_asked(child), nil)
end

T['a report'] = MiniTest.new_set()

T['a report']['reaches the office of the tab whose Report took it'] = function()
  office_stub.install(child)
  open_layout('office-life-report')

  deliver_report('done', 'tagged')

  eq(
    office_stub.told(child).reports,
    { { status = 'done', summary = 'tagged', task = 'Tag the release' } }
  )
end

T['a report']['reaches no office when the Report does not take it'] = function()
  office_stub.install(child)
  open_layout('office-life-report-untaken')

  child.lua([[require('aineo.report').receive_session_report(
    { status = 'done', summary = 'tagged', task = 'Tag the release' },
    'c9d64d84-5f2b-4c3e-9a1d-2b7e8f0a6c31',
    { start_token = 'no-such-token' }
  )]])

  eq(office_stub.told(child).reports, {})
end

return T
