--- The read tools' side of the report server: what `tools/list` says of
--- `terminal_output`, which reads a terminal of the calling tab the user
--- shared, and of `buffers` and `buffer_read`, which list the editor's open
--- buffers and read one, and the checking of their calls' arguments. The
--- editor does what a call asks, as it does a run tool's call
--- (`aineo.mcp.run_calls`).

local names = require('aineo.mcp.names')
local run_tools = require('aineo.mcp.run_tools')

local M = {}

--- The most one answer of `buffer_read` holds: lines, and bytes of their text.
M.BUFFER_READ_LIMITS = { lines = 400, bytes = 32768 }

--- What the descriptions of `terminal_output` and `buffer_read` say of how
--- the user shares a terminal.
local HOW_TO_SHARE = 'in the terminal, in Normal mode, the user presses `S`,'
  .. ' or runs `:Aineo terminal share`'

--- The annotations of every read tool: it reads and changes nothing, so
--- that Claude Code may take it as safe to call. No `_meta` asks the user
--- to approve a call (`aineo.mcp.run_tools`' `asks_every_call()`): reading
--- what the user shared, or has open, needs no approval.
---
---@return table
local function read_only()
  return { readOnlyHint = true }
end

--- The arguments that read only some lines, the same as `run_output`'s:
--- by a regex, how many of the matching lines, the last ones, and only those
--- after a line already read.
---
---@return table<string, table>
local function selection_properties()
  return {
    pattern = { type = 'string' },
    ignore_case = { type = 'boolean' },
    last = { type = 'integer', minimum = 1 },
    after_line = { type = 'integer', minimum = 0 },
  }
end

--- An input schema of an object whose properties are `properties`, and no
--- other.
---
---@param properties table<string, table>
---@return table
local function object_of(properties)
  return {
    type = 'object',
    properties = next(properties) and properties or vim.empty_dict(),
    additionalProperties = false,
  }
end

--- The tool that reads a shared terminal, as `tools/list` describes it.
---
---@return table
local function terminal_output_tool()
  return {
    name = names.TERMINAL_OUTPUT_TOOL,
    annotations = read_only(),
    description = table.concat({
      "Reads a terminal of the user's tab that the user shared with you:",
      'the shell of the terminal pane or an interactive shell of the run pane;',
      'it needs no approval, and it never types into the terminal or runs anything.',
      'A terminal is read only once the user has shared it: ' .. HOW_TO_SHARE .. '.',
      'Never guess: when no terminal is shared, ask the user to share the one to read.',
      '`terminal` picks a shared terminal by the name the answers give (`terminal`, `shell`, `shell-2`);',
      'without it, the only shared terminal is read.',
      'Filter first to keep your context small: pass `pattern`, for example `error|warn|fail`,',
      'and a small `last` (how many of the matching lines to read, the last ones;',
      '40 by default, with no maximum), then pass `after_line`, the `total` of the answer before,',
      'to read only what came after it.',
      run_tools.TERMINAL_ROWS_HELP,
      'The answer holds the numbered lines, the total number of lines,',
      'and how many earlier matching lines were left out.',
      run_tools.MATCH_BUDGET_HELP,
      '`terminal` and `pattern` are at most 4096 bytes.',
      '`pattern` is a Vim regex,',
      run_tools.VIM_REGEX_HELP,
    }, ' '),
    inputSchema = object_of(vim.tbl_extend('error', selection_properties(), {
      terminal = { type = 'string', minLength = 1 },
    })),
  }
end

--- The tool that lists the open buffers, as `tools/list` describes it.
---
---@return table
local function buffers_tool()
  return {
    name = names.BUFFERS_TOOL,
    annotations = read_only(),
    description = table.concat({
      "Lists the buffers open in the user's Neovim: the listed buffers, and a help, quickfix",
      "or location-list buffer shown in a window; aineo's own buffers are left out,",
      "but for a terminal of the user's tab that the user shared with you.",
      'Each line gives the number of the buffer, its kind (`file`, `terminal`, `scratch`, `help`',
      'or `quickfix`), its name or path, whether it has unsaved edits, and for a terminal',
      'whether it is shared, with the name `terminal_output` reads it by.',
      'It needs no approval. Read a buffer with `buffer_read`.',
    }, ' '),
    inputSchema = object_of({}),
  }
end

--- The tool that reads an open buffer, as `tools/list` describes it.
---
---@return table
local function buffer_read_tool()
  return {
    name = names.BUFFER_READ_TOOL,
    annotations = read_only(),
    description = table.concat({
      'Reads one of the buffers `buffers` lists, by its `number` or its `name`',
      "(its path, absolute or from the editor's working directory): its content as it is now,",
      "unsaved edits included, with the lines' numbers and the number of lines of the buffer.",
      'It needs no approval.',
      'Read a range with `from` and `to` (from 1, both included; the whole buffer when neither',
      'is given), or filter with `pattern`, `last` (40 by default), `after_line` and',
      '`ignore_case`, as `terminal_output` does; not both.',
      ('An answer holds at most %d lines and %d bytes, and says where it was cut:'):format(
        M.BUFFER_READ_LIMITS.lines,
        M.BUFFER_READ_LIMITS.bytes
      ),
      'read the rest from there.',
      'A terminal is read only once the user has shared it; read it with `terminal_output`.',
      "This reads what the user has open in the editor, outside Claude Code's own Read",
      'permission rules: read only what the task needs.',
    }, ' '),
    inputSchema = object_of(vim.tbl_extend('error', selection_properties(), {
      number = { type = 'integer', minimum = 1 },
      name = { type = 'string', minLength = 1 },
      from = { type = 'integer', minimum = 1 },
      to = { type = 'integer', minimum = 1 },
    })),
  }
end

--- The fields that read only some lines, in the order they are checked.
---@type aineo.mcp.RunField[]
local SELECTION_FIELDS = {
  { name = 'pattern', kind = 'text' },
  { name = 'ignore_case', kind = 'flag' },
  { name = 'last', kind = 'count', minimum = 1 },
  { name = 'after_line', kind = 'count', minimum = 0 },
}

--- The fields of each read tool, in the order they are checked
--- (`aineo.mcp.run_tools`' `validate_fields()`).
---@type table<string, aineo.mcp.RunField[]>
local FIELDS = {
  [names.TERMINAL_OUTPUT_TOOL] = vim.list_extend(
    { { name = 'terminal', kind = 'label' } },
    SELECTION_FIELDS
  ),
  [names.BUFFERS_TOOL] = {},
  [names.BUFFER_READ_TOOL] = vim.list_extend({
    { name = 'number', kind = 'count', minimum = 1 },
    { name = 'name', kind = 'label' },
    { name = 'from', kind = 'count', minimum = 1 },
    { name = 'to', kind = 'count', minimum = 1 },
  }, SELECTION_FIELDS),
}

--- Why the fields of a valid `buffer_read` call, `arguments`, do not make
--- one read: neither `number` nor `name`, or both, are given; a range
--- (`from`, `to`) is given with a field that filters; `to` comes before
--- `from`. Nil when they make one.
---
---@param arguments table
---@return string?
local function buffer_read_refusal(arguments)
  if (arguments.number == nil) == (arguments.name == nil) then
    return arguments.number == nil and 'number or name: expected one of them'
      or 'number or name: expected one of them, not both'
  end
  local is_range = arguments.from ~= nil or arguments.to ~= nil
  local filters = vim.iter(SELECTION_FIELDS):any(function(field)
    return arguments[field.name] ~= nil
  end)
  if is_range and filters then
    return 'from and to: a range is not read with pattern, ignore_case, last or after_line'
  end
  if arguments.from and arguments.to and arguments.to < arguments.from then
    return ('to: expected an integer of at least from, %d'):format(arguments.from)
  end
  return nil
end

--- What the report server is told of the tools it serves.
---@class aineo.mcp.ServerOptions
---@field read_buffers? boolean whether the tools that list and read the editor's buffers are served; true when not given

--- The read tools that read the editor's buffers, which the user may turn off.
local BUFFER_TOOLS = { [names.BUFFERS_TOOL] = true, [names.BUFFER_READ_TOOL] = true }

--- Whether `options` turn reading buffers off.
---
---@param options aineo.mcp.ServerOptions?
---@return boolean
local function reads_no_buffers(options)
  return options ~= nil and options.read_buffers == false
end

--- Whether `tool` is one of the read tools the server serves by `options`:
--- the buffer tools only while reading buffers is on.
---
---@param tool any
---@param options aineo.mcp.ServerOptions?
---@return boolean
function M.is_read_tool(tool, options)
  return FIELDS[tool] ~= nil and not (BUFFER_TOOLS[tool] and reads_no_buffers(options))
end

--- The call of the read tool `tool` that `arguments` make, or nil and why
--- they are refused, the reason naming the field: the fields of the tool,
--- as `aineo.mcp.run_tools`' `validate_fields()` checks them, and, for
--- `buffer_read`, that they make one read (`buffer_read_refusal()`).
---
---@param tool string one of the read tools
---@param arguments any
---@return aineo.mcp.RunCall? call
---@return string? refusal
function M.validate(tool, arguments)
  local call, refusal = run_tools.validate_fields(tool, FIELDS[tool], arguments)
  if not call then
    return nil, refusal
  end
  local read_refusal = tool == names.BUFFER_READ_TOOL and buffer_read_refusal(call.arguments)
  if read_refusal then
    return nil, read_refusal
  end
  return call
end

--- The read tools the server serves by `options`, as `tools/list` describes
--- them: `terminal_output`, then, while reading buffers is on, `buffers` and
--- `buffer_read`, in that order.
---
---@param options aineo.mcp.ServerOptions?
---@return table[]
function M.tools(options)
  if reads_no_buffers(options) then
    return { terminal_output_tool() }
  end
  return { terminal_output_tool(), buffers_tool(), buffer_read_tool() }
end

return M
