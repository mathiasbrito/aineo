--- What aineo does for a tab with a call of `buffers` or `buffer_read` its
--- Claude Code made: lists the buffers a person would call open in the
--- editor, and reads one of them as it is now, unsaved edits included. A
--- terminal is listed and read only when it is a shell terminal of the tab
--- the user shared (`aineo.entry.shared_terminals`); aineo's own buffers
--- (`aineo://…`) are left out.

local run_tools = require('aineo.entry.run_tools')
local shared_terminals = require('aineo.entry.shared_terminals')

local M = {}

--- The start of the name of every buffer aineo makes for itself.
local AINEO_BUFFER_PREFIX = 'aineo://'

--- The name a buffer without one is listed by.
local NO_NAME = '[No Name]'

--- The words for the agent that tell why nothing was read, an error.
---
---@param text string
---@return aineo.entry.ReadToolAnswer
local function failed(text)
  return { text = text, is_error = true }
end

--- A buffer the tools list.
---@class aineo.entry.OpenBuffer
---@field number integer
---@field name string its name or path, `[No Name]` when it has none
---@field kind 'file'|'terminal'|'scratch'|'help'|'quickfix'
---@field is_modified boolean whether it has unsaved edits
---@field terminal? aineo.entry.SharedTerminal for a terminal of the tab the user shared, which one

--- The kind of `buffer`, by its `'buftype'` and its name: a terminal, a
--- help or a quickfix buffer (a location list among them), a file — a
--- normal buffer with a name — or anything else, a scratch buffer.
---
---@param buffer integer
---@return 'file'|'terminal'|'scratch'|'help'|'quickfix'
local function kind_of(buffer)
  local buftype = vim.bo[buffer].buftype
  if buftype == 'terminal' or buftype == 'help' or buftype == 'quickfix' then
    return buftype
  end
  if buftype == '' and vim.api.nvim_buf_get_name(buffer) ~= '' then
    return 'file'
  end
  return 'scratch'
end

--- Whether a person would call `buffer` open: it is listed, or it is a help
--- or a quickfix buffer shown in a window.
---
---@param buffer integer
---@param kind string
---@return boolean
local function is_open(buffer, kind)
  if vim.bo[buffer].buflisted then
    return true
  end
  return (kind == 'help' or kind == 'quickfix') and #vim.fn.win_findbuf(buffer) > 0
end

--- The buffers the tools list for `tab`, by number: those a person would
--- call open (`is_open()`) but aineo's own, and the shell terminals of the
--- tab the user shared, which aineo makes unlisted.
---
---@param tab aineo.entry.SharedTerminalsTab
---@return aineo.entry.OpenBuffer[]
local function open_buffers(tab)
  local shared = {}
  for _, terminal in ipairs(shared_terminals.of_tab(tab)) do
    if terminal.is_shared then
      shared[terminal.buffer] = terminal
    end
  end
  local listed = {}
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    local name = vim.api.nvim_buf_get_name(buffer)
    local kind = kind_of(buffer)
    local is_listed = shared[buffer] ~= nil
      or (is_open(buffer, kind) and not vim.startswith(name, AINEO_BUFFER_PREFIX))
    if is_listed then
      table.insert(listed, {
        number = buffer,
        name = name ~= '' and name or NO_NAME,
        kind = kind,
        is_modified = vim.bo[buffer].modified,
        terminal = shared[buffer],
      })
    end
  end
  return listed
end

--- The line that lists `open`: its number, kind and name, and in brackets
--- whether it has unsaved edits and, for a terminal, whether it is shared.
---
---@param open aineo.entry.OpenBuffer
---@return string
local function listing_line(open)
  local notes = {}
  if open.is_modified then
    table.insert(notes, 'unsaved edits')
  end
  if open.terminal then
    table.insert(notes, ('shared: terminal_output reads it as "%s"'):format(open.terminal.name))
  elseif open.kind == 'terminal' then
    table.insert(notes, 'not shared')
  end
  local line = ('%d %s %s'):format(open.number, open.kind, open.name)
  return #notes > 0 and ('%s (%s)'):format(line, table.concat(notes, ', ')) or line
end

--- What `buffers` answers for `tab`: how many buffers are open, then a line
--- for each (`listing_line()`).
---
---@param tab aineo.entry.SharedTerminalsTab
---@return aineo.entry.ReadToolAnswer
function M.buffers(tab)
  local lines = vim.tbl_map(listing_line, open_buffers(tab))
  table.insert(lines, 1, ('buffers open: %d'):format(#lines))
  return { text = table.concat(lines, '\n'), is_error = false }
end

--- The buffer of `tab`'s list (`open_buffers()`) a `buffer_read` call
--- names: by its number, or by its name, as it is or as a path from the
--- editor's working directory; nil when no buffer of the list is the one.
---
---@param tab aineo.entry.SharedTerminalsTab
---@param arguments table the call's arguments
---@return aineo.entry.OpenBuffer?
local function buffer_named(tab, arguments)
  local path = arguments.name and vim.fn.fnamemodify(arguments.name, ':p')
  return vim.iter(open_buffers(tab)):find(function(open)
    if arguments.number then
      return open.number == arguments.number
    end
    return open.name == arguments.name or open.name == path
  end)
end

--- The header of a read of `open`: its name, its number and kind, whether it
--- has unsaved edits, and how many lines it holds, `count`.
---
---@param open aineo.entry.OpenBuffer
---@param count integer
---@return string
local function read_header(open, count)
  return ('%s (buffer %d, %s%s): %d %s in total'):format(
    open.name,
    open.number,
    open.kind,
    open.is_modified and ', unsaved edits' or '',
    count,
    count == 1 and 'line' or 'lines'
  )
end

--- Whether a `buffer_read` call filters (`pattern`, `ignore_case`, `last`,
--- `after_line`) rather than reads a range.
---
---@param arguments table
---@return boolean
local function filters(arguments)
  return arguments.pattern ~= nil
    or arguments.ignore_case ~= nil
    or arguments.last ~= nil
    or arguments.after_line ~= nil
end

--- The lines of `lines` from `from` to `to`, both included, as a selection
--- whose every line matches; `from` 1 and `to` the last line when not given.
---
---@param lines string[]
---@param from integer?
---@param to integer?
---@return aineo.run.Selection
local function range_of(lines, from, to)
  local read = {}
  for number = from or 1, math.min(to or #lines, #lines) do
    table.insert(read, { number = number, text = lines[number], is_match = true })
  end
  return { lines = read, total = #lines, omitted = 0 }
end

--- The first `bytes` bytes of `text`, the bytes of a character they would
--- cut in two left out.
---
---@param text string
---@param bytes integer
---@return string
local function first_bytes(text, bytes)
  local cut = bytes
  while
    cut > 0
    and text:byte(cut + 1)
    and text:byte(cut + 1) >= 0x80
    and text:byte(cut + 1) < 0xC0
  do
    cut = cut - 1
  end
  return text:sub(1, cut)
end

--- `selection` with at most `limits.lines` of its lines and `limits.bytes`
--- bytes of their text, the first ones, and the note that says where it was
--- cut — after the last line read whole, or in a first line too long to be
--- read whole, which is cut to the bytes it may hold (`first_bytes()`); no
--- note when nothing was cut.
---
---@param selection aineo.run.Selection
---@param limits { lines: integer, bytes: integer }
---@return aineo.run.Selection selection
---@return string? note
local function capped(selection, limits)
  local kept, bytes = {}, 0
  for _, line in ipairs(selection.lines) do
    if #kept == limits.lines or bytes + #line.text > limits.bytes then
      break
    end
    table.insert(kept, line)
    bytes = bytes + #line.text
  end
  if #kept == #selection.lines then
    return selection
  end
  local cut = ('(cut: an answer holds at most %d lines and %d bytes;'):format(
    limits.lines,
    limits.bytes
  )
  local first = selection.lines[1]
  if #kept == 0 then
    local part = vim.tbl_extend('force', first, { text = first_bytes(first.text, limits.bytes) })
    return vim.tbl_extend('force', selection, { lines = { part } }),
      ('%s line %d is read in part, the rest after it)'):format(cut, first.number)
  end
  return vim.tbl_extend('force', selection, { lines = kept }),
    ('%s read on after line %d)'):format(cut, kept[#kept].number)
end

--- The number of the terminal a `buffer_read` call names that the user has
--- not shared with the agent: `open`, the buffer of the list it names, when
--- that is a terminal that is no shared terminal of the tab, such as one the
--- user started with `:terminal`; with no buffer of the list named, the
--- buffer its number names when that is a terminal, such as the unlisted
--- shell of the terminal pane. Nil for any other buffer.
---
---@param arguments table
---@param open aineo.entry.OpenBuffer?
---@return integer?
local function unshared_terminal(arguments, open)
  if open then
    return (open.kind == 'terminal' and not open.terminal) and open.number or nil
  end
  local number = arguments.number
  if number and vim.api.nvim_buf_is_valid(number) and vim.bo[number].buftype == 'terminal' then
    return number
  end
  return nil
end

--- `lines` without the empty rows a terminal pads the end of its screen
--- with, as `terminal_output` reads it.
---
---@param lines string[]
---@return string[]
local function without_padding(lines)
  local count = #lines
  while count > 0 and lines[count] == '' do
    count = count - 1
  end
  return vim.list_slice(lines, 1, count)
end

--- What `buffer_read` answers for `tab`: under a header that names the
--- buffer and gives its number of lines (`read_header()`), the lines of the
--- range the call gives, from `from` to `to`, both included, or, when the
--- call filters, the lines it asks for, as `terminal_output` reads them
--- (`aineo.run`'s `read_lines()`; the empty lines that end the buffer are
--- never matched; a terminal's empty rows that pad its screen are no lines
--- of it). The answer holds no more than `aineo.mcp`'s
--- `buffer_read_limits()`, and says where it was cut (`capped()`). A buffer
--- the list does not hold (`buffer_named()`) is refused, reading nothing, and
--- so is a pattern that is no regex, and a terminal the user has not shared
--- (`unshared_terminal()`), the words saying to read it with
--- `terminal_output` once the user shares it; a listed buffer the editor has
--- not loaded is refused too, rather than read as empty.
---
---@param tab aineo.entry.SharedTerminalsTab
---@param arguments table the call's arguments
---@return aineo.entry.ReadToolAnswer
function M.buffer_read(tab, arguments)
  local open = buffer_named(tab, arguments)
  local terminal = unshared_terminal(arguments, open)
  if terminal then
    return failed(
      ('buffer %d is a terminal the user has not shared with you, so nothing of it was read;'):format(
        terminal
      ) .. ' once the user shares it, read it with terminal_output'
    )
  end
  if not open then
    return failed(
      arguments.number
          and ('buffer %d is none of the buffers `buffers` lists, so nothing was read'):format(
            arguments.number
          )
        or ('no buffer `buffers` lists is called "%s", so nothing was read'):format(arguments.name)
    )
  end
  if not vim.api.nvim_buf_is_loaded(open.number) then
    return failed(
      ('buffer %d is listed but not loaded: the editor has not read its file, so nothing was read'):format(
        open.number
      )
    )
  end
  local lines = vim.api.nvim_buf_get_lines(open.number, 0, -1, false)
  if open.kind == 'terminal' then
    lines = without_padding(lines)
  end
  local selection, failure
  if filters(arguments) then
    selection, failure = require('aineo.run').read_lines(lines, arguments)
  else
    selection = range_of(lines, arguments.from, arguments.to)
  end
  if not selection then
    return failed(failure)
  end
  local read, note = capped(selection, require('aineo.mcp').buffer_read_limits())
  local described = { read_header(open, #lines) }
  vim.list_extend(described, run_tools.selection_lines(read))
  if note then
    table.insert(described, note)
  end
  return { text = table.concat(described, '\n'), is_error = false }
end

return M
