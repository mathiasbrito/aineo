local MiniTest = require('mini.test')
local children = dofile('tests/helpers/child.lua')
local mcp_messages = dofile('tests/helpers/mcp_messages.lua')
local mcp_relay = dofile('tests/helpers/mcp_relay.lua')

local eq = MiniTest.expect.equality
local get = vim.tbl_get
local decoded = mcp_relay.decoded

--- The child Neovim a relay offers calls to: the user's editor.
local editor = MiniTest.new_child_neovim()

--- The start token the relay is told in each case.
local TOKEN = 'start-token-1'

local T = MiniTest.new_set({
  hooks = {
    post_case = mcp_relay.stop_all,
    post_once = editor.stop,
  },
})

--- The names of the tools the relay started with `env` lists, in order.
---
---@param env? table<string, string>
---@return string[]
local function listed_names(env)
  local relay = mcp_relay.start_relay(env)
  relay:send(mcp_messages.recorded('tools/list'))
  return vim.tbl_map(function(tool)
    return tool.name
  end, get(decoded(relay:next_line()), 'result', 'tools'))
end

--- The tools of the answer to `tools/list`, by name.
---
---@return table<string, table>
local function listed_tools()
  local relay = mcp_relay.start_relay()
  relay:send(mcp_messages.recorded('tools/list'))
  local by_name = {}
  for _, tool in ipairs(get(decoded(relay:next_line()), 'result', 'tools')) do
    by_name[tool.name] = tool
  end
  return by_name
end

T['tools/list'] = MiniTest.new_set()

T['tools/list']['lists terminal_output, buffers and buffer_read right after the run tools'] = function()
  local names = listed_names()

  eq(vim.list_slice(names, 5, 8), { 'run_stop', 'terminal_output', 'buffers', 'buffer_read' })
end

T['tools/list']['lists terminal_output alone of the read tools when reading buffers is turned off'] = function()
  local env =
    require('aineo.mcp').mcp_servers('', vim.v.progpath, { read_buffers = false }).aineo.env

  local names = listed_names(env)

  eq(vim.list_slice(names, 5, 7), { 'run_stop', 'terminal_output', 'test_layout' })
  eq(vim.tbl_contains(names, 'buffers'), false)
  eq(vim.tbl_contains(names, 'buffer_read'), false)
end

T['tools/list']['marks each read tool read-only, and asks no approval of the user'] =
  MiniTest.new_set({
    parametrize = { { 'terminal_output' }, { 'buffers' }, { 'buffer_read' } },
  })

T['tools/list']['marks each read tool read-only, and asks no approval of the user']['tool'] = function(
  name
)
  local tool = listed_tools()[name]

  eq(tool.annotations, { readOnlyHint = true })
  eq(tool._meta, nil)
end

T['tools/list']['teaches each read tool what it reads and how to keep the read small'] =
  MiniTest.new_set({
    parametrize = {
      { 'terminal_output', 'shared with you' },
      { 'terminal_output', 'needs no approval' },
      { 'terminal_output', 'never types into the terminal or runs anything' },
      { 'terminal_output', 'ask the user to share' },
      { 'terminal_output', '`:Aineo terminal share`' },
      { 'terminal_output', 'Filter first' },
      { 'terminal_output', '`after_line`, the `total` of the answer before' },
      { 'terminal_output', '`pattern` is a Vim regex' },
      { 'buffers', 'unsaved edits' },
      { 'buffers', 'needs no approval' },
      { 'buffers', 'shared' },
      { 'buffer_read', 'unsaved edits included' },
      { 'buffer_read', '`from` and `to`' },
      { 'buffer_read', 'at most 400 lines and 32768 bytes' },
      { 'buffer_read', 'outside Claude Code' },
      { 'buffer_read', '`terminal_output`' },
    },
  })

T['tools/list']['teaches each read tool what it reads and how to keep the read small']['given'] = function(
  name,
  taught
)
  local description = listed_tools()[name].description

  eq(description:find(taught, 1, true) ~= nil, true)
end

T['tools/list']['teaches terminal_output the Vim regex, the rows and the time bound as run_output does'] = function()
  local tools = listed_tools()
  local run_output = tools.run_output.description
  local regex_help = run_output:match('Vim regexes, (taken very magic.*)$')
  local rows_help = run_output:match('(Each line is a terminal row.-read again without it%.)')
  local budget_help = run_output:match('(Matching is stopped after.-simpler pattern%.)')

  local description = tools.terminal_output.description

  eq(description:find(regex_help, 1, true) ~= nil, true)
  eq(description:find(rows_help, 1, true) ~= nil, true)
  eq(description:find(budget_help, 1, true) ~= nil, true)
end

T['tools/list']['describes the arguments of each read tool as an object with no other property'] = function()
  local tools = listed_tools()

  eq(tools.terminal_output.inputSchema, {
    type = 'object',
    properties = {
      terminal = { type = 'string', minLength = 1 },
      pattern = { type = 'string' },
      ignore_case = { type = 'boolean' },
      last = { type = 'integer', minimum = 1 },
      after_line = { type = 'integer', minimum = 0 },
    },
    additionalProperties = false,
  })
  eq(tools.buffers.inputSchema, { type = 'object', properties = {}, additionalProperties = false })
  eq(tools.buffer_read.inputSchema, {
    type = 'object',
    properties = {
      number = { type = 'integer', minimum = 1 },
      name = { type = 'string', minLength = 1 },
      from = { type = 'integer', minimum = 1 },
      to = { type = 'integer', minimum = 1 },
      pattern = { type = 'string' },
      ignore_case = { type = 'boolean' },
      last = { type = 'integer', minimum = 1 },
      after_line = { type = 'integer', minimum = 0 },
    },
    additionalProperties = false,
  })
end

--- The `tools/call` result of one text item, a tool error when `is_error`.
---
---@param text string
---@param is_error boolean
---@return table
local function result_of(text, is_error)
  return { isError = is_error, content = { { type = 'text', text = text } } }
end

T['a call'] = MiniTest.new_set()

T['a call']['whose arguments are refused is a tool error naming the field, and no editor is asked'] =
  MiniTest.new_set({
    parametrize = {
      { 'terminal_output', 42, 'arguments: expected an object' },
      { 'terminal_output', { terminal = '' }, 'terminal: expected a non-empty string' },
      { 'terminal_output', { pattern = 5 }, 'pattern: expected a string' },
      { 'terminal_output', { last = 0 }, 'last: expected an integer of at least 1' },
      {
        'terminal_output',
        { after_line = -1 },
        'after_line: expected an integer of at least 0',
      },
      { 'terminal_output', { ignore_case = 1 }, 'ignore_case: expected true or false' },
      { 'terminal_output', { exclude = 'x' }, 'exclude: not a field of terminal_output' },
      { 'buffers', { all = true }, 'all: not a field of buffers' },
      { 'buffer_read', vim.empty_dict(), 'number or name: expected one of them' },
      {
        'buffer_read',
        { number = 1, name = 'a' },
        'number or name: expected one of them, not both',
      },
      { 'buffer_read', { number = 0 }, 'number: expected an integer of at least 1' },
      { 'buffer_read', { name = '' }, 'name: expected a non-empty string' },
      { 'buffer_read', { number = 1, from = 0 }, 'from: expected an integer of at least 1' },
      {
        'buffer_read',
        { number = 1, from = 5, to = 2 },
        'to: expected an integer of at least from, 5',
      },
      {
        'buffer_read',
        { number = 1, to = 3, pattern = 'x' },
        'from and to: a range is not read with pattern, ignore_case, last or after_line',
      },
      {
        'buffer_read',
        { number = 1, from = 1, after_line = 3 },
        'from and to: a range is not read with pattern, ignore_case, last or after_line',
      },
      { 'buffer_read', { number = 1, exclude = 'x' }, 'exclude: not a field of buffer_read' },
    },
  })

T['a call']['whose arguments are refused is a tool error naming the field, and no editor is asked']['given'] = function(
  tool,
  arguments,
  refusal
)
  local relay = mcp_relay.start_relay()

  relay:send(mcp_messages.tools_call(tool, arguments, 7))

  eq(
    get(decoded(relay:next_line()), 'result'),
    result_of('aineo refused the call: ' .. refusal, true)
  )
end

T['a call']['of a buffer tool, with reading buffers turned off, is answered as a tool the server does not have'] =
  MiniTest.new_set({
    parametrize = { { 'buffers', vim.empty_dict() }, { 'buffer_read', { number = 1 } } },
  })

T['a call']['of a buffer tool, with reading buffers turned off, is answered as a tool the server does not have']['given'] = function(
  tool,
  arguments
)
  local relay = mcp_relay.start_relay(
    require('aineo.mcp').mcp_servers('', vim.v.progpath, { read_buffers = false }).aineo.env
  )

  relay:send(mcp_messages.tools_call(tool, arguments, 7))

  eq(
    get(decoded(relay:next_line()), 'error'),
    { code = -32602, message = 'Unknown tool: ' .. tool }
  )
end

T['mcp_servers()'] = MiniTest.new_set()

T['mcp_servers()']['tells the report server nothing of reading buffers unless it is turned off'] = function()
  local mcp = require('aineo.mcp')

  eq(mcp.mcp_servers('addr', 'nvim').aineo.env, { AINEO_EDITOR_ADDRESS = 'addr' })
  eq(
    mcp.mcp_servers('addr', 'nvim', { read_buffers = true }).aineo.env,
    { AINEO_EDITOR_ADDRESS = 'addr' }
  )
  eq(
    mcp.mcp_servers('addr', 'nvim', { read_buffers = false }).aineo.env,
    { AINEO_EDITOR_ADDRESS = 'addr', AINEO_READ_BUFFERS = '0' }
  )
end

T['a valid call'] = MiniTest.new_set()

T['a valid call']['reaches the run-call handler of the editor that started Claude Code, whose words answer Claude'] =
  MiniTest.new_set({
    parametrize = {
      { 'terminal_output', { terminal = 'shell', last = 5, ignore_case = false } },
      { 'buffers', vim.empty_dict() },
      { 'buffer_read', { number = 3, from = 2, to = 9 } },
      { 'buffer_read', { name = 'a.lua', pattern = 'x', after_line = 4 } },
    },
  })

T['a valid call']['reaches the run-call handler of the editor that started Claude Code, whose words answer Claude']['given'] = function(
  tool,
  arguments
)
  children.restart(editor)
  editor.lua([[require('aineo.mcp').on_run_called(function(run_call, start_token)
    _G.called = { run_call, start_token }
    return { text = 'read', is_error = false }
  end)]])
  local relay =
    mcp_relay.start_relay({ AINEO_EDITOR_ADDRESS = editor.job.address, AINEO_START_TOKEN = TOKEN })

  relay:send(mcp_messages.tools_call(tool, arguments, 7))

  eq(get(decoded(relay:next_line()), 'result'), result_of('read', false))
  eq(editor.lua_get('_G.called'), { { tool = tool, arguments = arguments }, TOKEN })
end

return T
