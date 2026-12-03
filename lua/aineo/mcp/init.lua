--- aineo's MCP home, `require('aineo.mcp')`: the report server Claude Code
--- runs, described for Claude Code's `--mcp-config` and `--allowedTools`,
--- with its tools — the report, the announcement of a worktree an agent
--- works in and its branches, the three that run a command in the run
--- pane, read what it printed and stop it, the one that tells aineo how
--- a project lays out its tests, the walkthrough's, and the three that read
--- a terminal the user shared and the editor's open buffers — and the words
--- that tell Claude Code's agents of all but the first.

local editors = require('aineo.mcp.editors')
local names = require('aineo.mcp.names')
local processes = require('aineo.mcp.processes')
local read_tools = require('aineo.mcp.read_tools')
local walkthrough_tool = require('aineo.mcp.walkthrough_tool')
local work_tool = require('aineo.mcp.work')

local M = {}

--- The relay script, beside this file.
local RELAY =
  vim.fs.joinpath(vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h'), 'relay.lua')

--- The MCP servers aineo gives Claude Code, in the format of its
--- `--mcp-config`: the report server, as a stdio server Claude Code starts as
--- `<editor_program> --headless --clean --cmd 'set noloadplugins' -l <relay>`,
--- told the address of the editor to deliver reports to. `--clean` leaves out
--- the user's configuration and site directories, but not the system's
--- (`$XDG_CONFIG_DIRS`, `$XDG_DATA_DIRS`), whose plugins would still load and
--- could write to the relay's stdout; `noloadplugins` loads none.
---
--- With `options.read_buffers` false, the report server is told so in its
--- environment, and neither lists nor takes the tools that list and read
--- the editor's buffers (`aineo.mcp.read_tools`).
---
--- Raises an error naming the argument that is not a string.
---
---@param editor_address string the editor's server address (`v:servername`)
---@param editor_program string the editor's own program (`v:progpath`)
---@param options? aineo.mcp.ServerOptions what the server serves; reading buffers is on when not given
---@return table<string, { type: string, command: string, args: string[], env: table<string, string> }>
function M.mcp_servers(editor_address, editor_program, options)
  vim.validate('editor_address', editor_address, 'string')
  vim.validate('editor_program', editor_program, 'string')
  local env = { [names.EDITOR_ADDRESS_VARIABLE] = editor_address }
  if options and options.read_buffers == false then
    env[names.READ_BUFFERS_VARIABLE] = '0'
  end
  return {
    [names.SERVER_NAME] = {
      type = 'stdio',
      command = editor_program,
      args = { '--headless', '--clean', '--cmd', 'set noloadplugins', '-l', RELAY },
      env = env,
    },
  }
end

--- `servers`, MCP servers in the format of `mcp_servers()`, with aineo's
--- report server among them, if it is, told `start_token`, the token of the
--- start of Claude Code that runs it, in its environment: the report server
--- then finds its Claude Code's record of that start. `servers` is not
--- changed.
---
---@param servers table<string, table>
---@param start_token string
---@return table<string, table>
function M.with_start_token(servers, start_token)
  local report_server = servers[names.SERVER_NAME]
  if not report_server then
    return servers
  end
  local told = vim.deepcopy(servers)
  told[names.SERVER_NAME].env =
    vim.tbl_extend('force', report_server.env or {}, { [names.START_TOKEN_VARIABLE] = start_token })
  return told
end

--- The name Claude Code gives the report tool: `mcp__<server>__<tool>`.
---
---@return string
function M.report_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.REPORT_TOOL)
end

--- The name Claude Code gives the announcement tool: `mcp__<server>__<tool>`.
---
---@return string
function M.announce_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.ANNOUNCE_TOOL)
end

--- The name Claude Code gives the tool that runs a command: `mcp__<server>__<tool>`.
---
---@return string
function M.run_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.RUN_TOOL)
end

--- The name Claude Code gives the tool that reads output: `mcp__<server>__<tool>`.
---
---@return string
function M.run_output_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.RUN_OUTPUT_TOOL)
end

--- The name Claude Code gives the tool that stops a process: `mcp__<server>__<tool>`.
---
---@return string
function M.run_stop_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.RUN_STOP_TOOL)
end

--- The name Claude Code gives the tool that reads a shared terminal:
--- `mcp__<server>__<tool>`.
---
---@return string
function M.terminal_output_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.TERMINAL_OUTPUT_TOOL)
end

--- The name Claude Code gives the test layout tool: `mcp__<server>__<tool>`.
---
---@return string
function M.test_layout_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.TEST_LAYOUT_TOOL)
end

--- The name Claude Code gives the walkthrough tool: `mcp__<server>__<tool>`.
---
---@return string
function M.walkthrough_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.WALKTHROUGH_TOOL)
end

--- The name Claude Code gives the walkthrough plan tool:
--- `mcp__<server>__<tool>`.
---
---@return string
function M.walkthrough_plan_tool_name()
  return ('mcp__%s__%s'):format(names.SERVER_NAME, names.WALKTHROUGH_PLAN_TOOL)
end

--- The most one answer of `buffer_read` holds, as its description tells
--- Claude: `lines` lines, and `bytes` bytes of their text.
---
---@return { lines: integer, bytes: integer }
function M.buffer_read_limits()
  return vim.deepcopy(read_tools.BUFFER_READ_LIMITS)
end

--- The tools Claude Code may call without asking the user (its
--- `--allowedTools`): the report tool, the announcement tool, the tool
--- that reads the output of a process, the test layout tool, the
--- walkthrough plan and step tools, and the read tools the server serves by
--- `options` (`aineo.mcp.read_tools`' `tools()`: the buffer tools only
--- while reading buffers is on), in that order, and nothing else — the
--- tools that run a command and stop one stay with the user's approval.
---
---@param options? aineo.mcp.ServerOptions
---@return string[]
function M.allowed_mcp_tools(options)
  local allowed = {
    M.report_tool_name(),
    M.announce_tool_name(),
    M.run_output_tool_name(),
    M.test_layout_tool_name(),
    M.walkthrough_plan_tool_name(),
    M.walkthrough_tool_name(),
  }
  for _, tool in ipairs(read_tools.tools(options)) do
    table.insert(allowed, ('mcp__%s__%s'):format(names.SERVER_NAME, tool.name))
  end
  return allowed
end

--- The paragraph appended to Claude Code's system prompt after the test
--- layout's sentence: how a walkthrough of code goes, how its plan is sent to
--- the walkthrough pane, and in what order the plan is built
--- (`aineo.mcp.walkthrough_tool`'s `PLAN_ORDER` and `PACE`).
---
---@return string
function M.walkthrough_instructions()
  return (
    'aineo can walk the user through code in Neovim. When the user asks for a walkthrough of'
    .. ' code, build its plan, tell the user the plan is done and ask whether to start, and show'
    .. ' nothing until the user says yes. Once the user says yes, send the plan with `%s` before'
    .. ' step 1: a `summary` saying what the walkthrough is about, `covers` listing the features'
    .. " and changes it goes through, and its `steps`; the user's walkthrough pane shows it."
    .. ' Then call `%s` to show a step: it opens a file in the middle window with an explanation'
    .. ' above the lines it is about, and needs no approval. %s %s'
    .. " A file of a repository other than the session's is shown only once you have called `%s`"
    .. ' for its checkout with the branch checked out there, also for code you only read and want'
    .. ' to explain.'
  ):format(
    M.walkthrough_plan_tool_name(),
    M.walkthrough_tool_name(),
    walkthrough_tool.PACE,
    walkthrough_tool.PLAN_ORDER,
    M.announce_tool_name()
  )
end

--- The sentence appended to Claude Code's system prompt after the run
--- tools' paragraph: when to tell aineo how the project lays out its tests,
--- naming `preset_ids`, the presets the tool knows.
---
---@param preset_ids string[]
---@return string
function M.test_layout_instructions(preset_ids)
  return (
    'Call `%s` once per project, when you first learn how the project lays out its tests,'
    .. ' with presets when one fits: %s.'
  ):format(M.test_layout_tool_name(), table.concat(preset_ids, ', '))
end

--- The paragraph appended to Claude Code's system prompt after the
--- announcement's, which tells the main agent to run and stop a process only
--- when the user explicitly asks, and how to read what a process printed
--- without filling its context.
---
---@return string
function M.run_instructions()
  return (
    'aineo can run commands in its run pane in Neovim.'
    .. ' Call `%s` only when the user explicitly asks you to run something,'
    .. ' for example "run the backend", and `%s` only when the user explicitly asks you to stop it;'
    .. ' never on your own initiative. Claude Code asks the user to approve every such call.'
    .. ' To see what a process printed, call `%s`, which needs no approval:'
    .. ' filter first to keep your context small, with `pattern`, a Vim regex such as `error|warn|fail`'
    .. ' (very magic: escape `= @ %% & ~ { < >` with a backslash to match them literally, as in `level\\=error`),'
    .. ' a small `last` (40 by default, with no maximum), and then `after_line`,'
    .. ' the `total` of the answer before, to read only what is new; `ignore_case` is true by default.'
    .. ' Each line is a terminal row, and a resize renumbers the rows:'
    .. ' if `total` is smaller than your last `after_line`, read again without it.'
    .. ' `%s` does not read the interactive shells of the run pane:'
    .. ' `%s` reads them once the user shared them.'
  ):format(
    M.run_tool_name(),
    M.run_stop_tool_name(),
    M.run_output_tool_name(),
    M.run_output_tool_name(),
    M.terminal_output_tool_name()
  )
end

--- The paragraph appended to Claude Code's system prompt after the run
--- tools' paragraph: that a terminal is read only once the user shared it,
--- that the agent asks the user to share one rather than guess, and how it
--- reads only what is new; then, unless `options` turn reading buffers off,
--- what the buffer tools read, and to keep each read small.
---
---@param options? aineo.mcp.ServerOptions
---@return string
function M.read_instructions(options)
  local paragraph = (
    'aineo lets you read what the user shows you in Neovim, with tools that need no approval.'
    .. ' Read a terminal with `%s` only once the user has shared it with you:'
    .. ' the user shares one in the terminal, in Normal mode, with `S`, or with `:Aineo terminal share`.'
    .. ' When no terminal is shared, ask the user to share the one to read; never guess.'
    .. ' Read it as `%s` reads a process: filter with `pattern` and a small `last`,'
    .. ' then pass `after_line`, the `total` of the answer before, to read only what is new.'
  ):format(M.terminal_output_tool_name(), M.run_output_tool_name())
  if options and options.read_buffers == false then
    return paragraph
  end
  return paragraph
    .. (
      ' `mcp__%s__%s` lists the buffers open in the editor, and `mcp__%s__%s`'
      .. ' reads one as it is now, unsaved edits included; keep each read small, with a range or a `pattern`.'
    ):format(names.SERVER_NAME, names.BUFFERS_TOOL, names.SERVER_NAME, names.BUFFER_READ_TOOL)
end

--- The paragraph appended to Claude Code's system prompt after the report's
--- instructions: the announcement tool's own rule, which every agent and
--- subagent follows — when to call it and with what — and that its reply
--- asks for nothing but a refusal, which the agent corrects and calls again.
---
---@return string
function M.announce_instructions()
  return (
    'Required for every agent and subagent: call `%s` once per worktree you work in,'
    .. ' right after you create the worktree or a branch in it, and again whenever the set of'
    .. " branches you are working on there changes, with the absolute path of the worktree's"
    .. ' folder, a short label,'
    .. ' and every branch you are working on there with the commit it was created from.'
    .. work_tool.OTHER_REPOSITORY_RULE
    .. ' It only informs aineo: if it refuses, correct the call as the refusal says and call again;'
    .. ' otherwise do not act on its reply.'
  ):format(M.announce_tool_name())
end

--- The context a `SubagentStart` hook adds for each subagent, which never
--- gets the appended system prompt: the paragraph of
--- `announce_instructions()`, then one sentence for a subagent started in a
--- worktree made for its task.
---
---@return string
function M.subagent_announce_context()
  return M.announce_instructions()
    .. ' If you started in a git worktree made for your task, call it once, now,'
    .. " with the absolute path of that worktree's folder, a short label, and the branch you are on"
    .. ' with the commit it was made from.'
end

--- Lists the editor `entry` describes among the running aineo editors under
--- `state_directory`, in place of its entry before, so that a report of the
--- session it follows can reach it when the editor that started its Claude
--- Code cannot (`aineo.mcp.editors`). An editor with several tabs lists
--- each under the key it gives the tab, `entry.tab` (a string): the entries
--- of one address and different tabs are files of their own, and writing one
--- replaces only the entry of that address and tab; an entry with no `tab`
--- is the editor's alone.
---
--- Raises an error when `entry.tab` is not a string, and one naming the file
--- when the entry cannot be written.
---
---@param state_directory string
---@param entry aineo.mcp.EditorEntry
function M.write_editor_entry(state_directory, entry)
  editors.write_entry(state_directory, entry)
end

--- Takes the editor at `address` off the list of running aineo editors, as
--- it quits: its entry of the tab `tab` alone when given one, else every
--- entry of the address, the one with no tab included.
---
---@param state_directory string
---@param address string
---@param tab string?
function M.remove_editor_entry(state_directory, address, tab)
  editors.remove_entry(state_directory, address, tab)
end

--- Makes the editor at `address` the claimant of `session`, the time of its
--- claim `claimed` microseconds of the wall clock: the session's reports go
--- to it first, before the editor that started its Claude Code, until
--- another editor claims the session or it lets the claim go
--- (`release_claim()`). A newer claim replaces it whole.
---
--- Raises an error naming the file when the claim cannot be written.
---
---@param state_directory string
---@param session string
---@param address string
---@param claimed integer
function M.claim_session(state_directory, session, address, claimed)
  editors.claim(state_directory, session, address, claimed)
end

--- The address of the editor that claims `session` now, or nil when no
--- editor does.
---
---@param state_directory string
---@param session string
---@return string?
function M.session_claimant(state_directory, session)
  local claim = editors.read_claim(state_directory, session)
  return claim and claim.address
end

--- Lets go the claim of `session` if it still names the editor at
--- `address`: a newer claimant's claim is kept.
---
---@param state_directory string
---@param session string
---@param address string
function M.release_claim(state_directory, session, address)
  editors.release(state_directory, session, address)
end

--- The addresses of the running editors to tell that a Claude Code switched
--- from the session `left`: the claimant of `left`, and each editor that
--- follows `left` by a claim of it, but `excluded`, the editor that started
--- that Claude Code (`aineo.mcp.editors`). Each is told through
--- `receive_followed_switch()`.
---
---@param state_directory string
---@param left string
---@param excluded string?
---@return string[]
function M.switch_followers(state_directory, left, excluded)
  return editors.switch_followers(state_directory, left, excluded)
end

--- The handler `on_followed_switch()` registered, called with each switch
--- told to this editor.
---@type fun(left: string, new: string)?
local followed_switch_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each switch of a Claude Code it does not run that is told to it
--- (`receive_followed_switch()`): `handler(left, new)`, with the session
--- left and the new one. Its strategy is the composition root's: plain
--- dependency inversion, bound once at start.
---
---@param handler fun(left: string, new: string)
function M.on_followed_switch(handler)
  followed_switch_handler = handler
end

--- Takes a switch of a Claude Code this editor does not run, from `left` to
--- `new`, as the deliverer of the hook that completed it tells it
--- (`switch_followers()`): the handler `on_followed_switch()` registered is
--- called with them from a callback scheduled now, never in the RPC handler
--- that calls this, so that the editor answers the deliverer at once. With
--- no handler registered it does nothing.
---
---@param left string
---@param new string
function M.receive_followed_switch(left, new)
  vim.schedule(function()
    if followed_switch_handler then
      followed_switch_handler(left, new)
    end
  end)
end

--- The handler `on_work_announced()` registered, called with each
--- announcement a relay offers this editor.
---@type fun(work: aineo.mcp.Work, start_token: string): boolean|string|{ note: string }|nil
local work_announced_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each announcement of a worktree an agent works in, and its branches, which
--- the relay of a Claude Code this editor started offers it, or aineo's own
--- hook in that Claude Code (`receive_work_announcement()`):
--- `handler(work, start_token)`, with the announcement — its folder normalised —
--- and the token of the start of Claude Code whose agent made it, returns
--- whether it took it, possibly with a note in words for the agent
--- (`{ note = string }`), or why it refuses it, in words for the agent. Its
--- strategy is the composition root's: plain dependency inversion, bound
--- once at start.
---
---@param handler fun(work: aineo.mcp.Work, start_token: string): boolean|string|{ note: string }
function M.on_work_announced(handler)
  work_announced_handler = handler
end

--- Takes an announcement a relay offers, `work` of the start `start_token`,
--- and answers whether this editor took it, or why it refuses it: what the
--- handler `on_work_announced()` registered answers — a string is the
--- refusal, `true` taken, a table with a `note` taken with that note for the
--- agent, anything else not; false with no handler registered. Called in the RPC request that offers it, so the handler
--- answers without waiting on the relay; it may wait a bounded time on git.
---
---@param work aineo.mcp.Work
---@param start_token string
---@return boolean|string|{ note: string } taken `true` when taken, `{ note }` when taken with a note, or the words of its refusal
function M.receive_work_announcement(work, start_token)
  if not work_announced_handler then
    return false
  end
  local answer = work_announced_handler(work, start_token)
  if type(answer) == 'string' then
    return answer
  end
  if type(answer) == 'table' and type(answer.note) == 'string' then
    return { note = answer.note }
  end
  return answer == true
end

--- The handler `on_run_called()` registered, called with each call of a run
--- tool a relay offers this editor.
---@type fun(run_call: aineo.mcp.RunCall, start_token: string): { text: string, is_error: boolean }|false
local run_called_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each call of a run tool, which the relay of a Claude Code this
--- editor started offers it (`receive_run_call()`): `handler(run_call,
--- start_token)`, with the call and the token of the start of the Claude
--- Code whose agent made it, answers at once the words for the agent and
--- whether they are an error, or `false` when it does not take the call. Its
--- strategy is the composition root's: plain dependency inversion, bound
--- once at start.
---
---@param handler fun(run_call: aineo.mcp.RunCall, start_token: string): { text: string, is_error: boolean }|false
function M.on_run_called(handler)
  run_called_handler = handler
end

--- Takes a call of a run tool a relay offers, `run_call` of the start
--- `start_token`, and answers what the handler `on_run_called()` registered
--- answers: the words for the agent and whether they are an error, or
--- `false` when it does not take the call or none is registered. Called in
--- the RPC request that offers it, so the handler answers without waiting on
--- anything that waits on the relay.
---
---@param run_call aineo.mcp.RunCall
---@param start_token string
---@return { text: string, is_error: boolean }|false
function M.receive_run_call(run_call, start_token)
  if not run_called_handler then
    return false
  end
  return run_called_handler(run_call, start_token)
end

--- The handler `on_test_layout_declared()` registered, called with each
--- call of the test layout tool a relay offers this editor.
---@type fun(call: aineo.mcp.TestLayoutCall, start_token: string): { text: string, is_error: boolean }|false
local test_layout_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each call of the test layout tool, which the relay of a Claude Code
--- this editor started offers it (`receive_test_layout()`):
--- `handler(call, start_token)` keeps the layout the call states and
--- answers the words for the agent and whether they are an error, or
--- `false` when it does not take the call. Its strategy is the composition
--- root's: plain dependency inversion, bound once at start.
---
---@param handler fun(call: aineo.mcp.TestLayoutCall, start_token: string): { text: string, is_error: boolean }|false
function M.on_test_layout_declared(handler)
  test_layout_handler = handler
end

--- Takes a call of the test layout tool a relay offers, `call` of the start
--- `start_token`, and answers what the handler `on_test_layout_declared()`
--- registered answers, or `false` when none is registered. Called in the
--- RPC request that offers it.
---
---@param call aineo.mcp.TestLayoutCall
---@param start_token string
---@return { text: string, is_error: boolean }|false
function M.receive_test_layout(call, start_token)
  if not test_layout_handler then
    return false
  end
  return test_layout_handler(call, start_token)
end

--- The handler `on_walkthrough_stepped()` registered, called with each
--- call of the walkthrough tool a relay offers this editor.
---@type fun(call: aineo.mcp.WalkthroughCall, start_token: string): { text: string, is_error: boolean }|false
local walkthrough_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each call of the walkthrough tool, which the relay of a Claude Code
--- this editor started offers it (`receive_walkthrough_step()`):
--- `handler(call, start_token)`, with the call and the token of the start of
--- the Claude Code whose agent made it, shows the step the call gives and
--- answers the words for the agent and whether they are an error, or `false`
--- when it does not take the call. Its strategy is the composition root's:
--- plain dependency inversion, bound once at start.
---
---@param handler fun(call: aineo.mcp.WalkthroughCall, start_token: string): { text: string, is_error: boolean }|false
function M.on_walkthrough_stepped(handler)
  walkthrough_handler = handler
end

--- Takes a call of the walkthrough tool a relay offers, `call` of the start
--- `start_token`, and answers what the handler `on_walkthrough_stepped()`
--- registered answers, or `false` when none is registered. Called in the
--- RPC request that offers it.
---
---@param call aineo.mcp.WalkthroughCall
---@param start_token string
---@return { text: string, is_error: boolean }|false
function M.receive_walkthrough_step(call, start_token)
  if not walkthrough_handler then
    return false
  end
  return walkthrough_handler(call, start_token)
end

--- The handler `on_walkthrough_planned()` registered, called with each call
--- of the walkthrough plan tool a relay offers this editor.
---@type fun(call: aineo.mcp.WalkthroughPlanCall, start_token: string): { text: string, is_error: boolean }|false
local walkthrough_plan_handler

--- Registers `handler`, in place of any before, as what this editor does
--- with each call of the walkthrough plan tool, which the relay of a Claude
--- Code this editor started offers it (`receive_walkthrough_plan()`):
--- `handler(call, start_token)`, with the call and the token of the start of
--- the Claude Code whose agent made it, shows the plan the call gives and
--- answers the words for the agent and whether they are an error, or `false`
--- when it does not take the call. Its strategy is the composition root's:
--- plain dependency inversion, bound once at start.
---
---@param handler fun(call: aineo.mcp.WalkthroughPlanCall, start_token: string): { text: string, is_error: boolean }|false
function M.on_walkthrough_planned(handler)
  walkthrough_plan_handler = handler
end

--- Takes a call of the walkthrough plan tool a relay offers, `call` of the
--- start `start_token`, and answers what the handler
--- `on_walkthrough_planned()` registered answers, or `false` when none is
--- registered. Called in the RPC request that offers it.
---
---@param call aineo.mcp.WalkthroughPlanCall
---@param start_token string
---@return { text: string, is_error: boolean }|false
function M.receive_walkthrough_plan(call, start_token)
  if not walkthrough_plan_handler then
    return false
  end
  return walkthrough_plan_handler(call, start_token)
end

--- Records what a session hook of the Claude Code process `hook.pid` told —
--- its `event` of `session`, the hook begun at `ran` by `vim.uv.hrtime()`,
--- for the start `token` in `working_directory` — and returns the switches
--- it completed, each from the session left to the new one
--- (`aineo.mcp.processes`).
---
--- Raises an error naming the file when the record cannot be written.
---
---@param state_directory string
---@param hook { pid: integer, token: string, event: string, session: string, ran: number, working_directory: string }
---@return { left: string, new: string }[]
function M.record_session_event(state_directory, hook)
  return processes.record_event(state_directory, hook)
end

--- Records, as the report server starts, its Claude Code process
--- `server.pid`, of the start `server.token`, on its first session
--- `server.session` in `server.working_directory` — for a Claude Code whose
--- session hooks do not run, so that its reports still find their session
--- and `running_sessions()` lists it (`aineo.mcp.processes`).
---
---@param state_directory string
---@param server { pid: integer, token: string, session: string, working_directory: string }
function M.record_server_start(state_directory, server)
  processes.record_server_start(state_directory, server)
end

--- The sessions that have a running Claude Code in `working_directory`, by
--- the records of the Claude Code processes aineo started, whose pid still
--- runs; the records of processes that have ended are removed.
---
---@param state_directory string
---@param working_directory string
---@return string[]
function M.running_sessions(state_directory, working_directory)
  return processes.running_sessions(state_directory, working_directory)
end

--- Whether a Claude Code process aineo started runs on `session` now, in
--- any directory, by the records of the processes whose pid still runs; the
--- records of processes that have ended are removed.
---
---@param state_directory string
---@param session string
---@return boolean
function M.is_session_running(state_directory, session)
  return processes.is_running(state_directory, session)
end

--- The session the Claude Code process `pid`, of the start `token`, is on,
--- as its record holds it; nil when there is no record of that start.
---
---@param state_directory string
---@param pid integer
---@param token string
---@return string?
function M.process_session(state_directory, pid, token)
  return processes.session_of(state_directory, pid, token)
end

return M
