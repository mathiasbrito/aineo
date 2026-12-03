--- What aineo does for a tab with a call of a read tool its Claude Code made
--- (`aineo.mcp`'s read tools): reads a shell terminal of the tab the user
--- shared (`aineo.entry.shared_terminals`), and lists and reads the editor's
--- open buffers (`aineo.entry.buffer_tools`). It never types into a terminal
--- and never runs anything.

local buffer_tools = require('aineo.entry.buffer_tools')
local run_tools = require('aineo.entry.run_tools')
local shared_terminals = require('aineo.entry.shared_terminals')

local M = {}

--- How the user shares a terminal, as the words for the agent say it.
local HOW_TO_SHARE = 'in that terminal, in Normal mode, the user presses S,'
  .. ' or runs :Aineo terminal share'

--- What a call is answered with: the words for the agent, and whether they
--- are an error.
---@class aineo.entry.ReadToolAnswer
---@field text string
---@field is_error boolean

--- What a call needs of the editor.
---@class aineo.entry.ReadToolsContext
---@field read_buffers boolean whether the user lets the agent read the editor's buffers (`mcp.read_buffers`)

--- The words for the agent that tell what was read, no error.
---
---@param text string
---@return aineo.entry.ReadToolAnswer
local function done(text)
  return { text = text, is_error = false }
end

--- The words for the agent that tell why nothing was read, an error.
---
---@param text string
---@return aineo.entry.ReadToolAnswer
local function failed(text)
  return { text = text, is_error = true }
end

--- The names of `terminals`, joined, or `none`.
---
---@param terminals aineo.entry.SharedTerminal[]
---@return string
local function names_of(terminals)
  if #terminals == 0 then
    return 'none'
  end
  return table.concat(
    vim.tbl_map(function(terminal)
      return terminal.name
    end, terminals),
    ', '
  )
end

--- The shell terminal of `tab` a `terminal_output` call reads, or nil and
--- the words for the agent that say why none is read: the one `name` names
--- when it is shared; without a name, the only shared one. No terminal has
--- the name, which the words answer with the terminals there are and those
--- shared; several are shared and none is named; the user has shared none of
--- the tab's terminals, or not the one named, and the words say how the user
--- shares one.
---
---@param tab aineo.entry.SharedTerminalsTab
---@param name string?
---@return aineo.entry.SharedTerminal? terminal
---@return aineo.entry.ReadToolAnswer? refusal
local function terminal_to_read(tab, name)
  local terminals = shared_terminals.of_tab(tab)
  local shared = vim.tbl_filter(function(terminal)
    return terminal.is_shared
  end, terminals)
  if name then
    local named = vim.iter(terminals):find(function(terminal)
      return terminal.name == name
    end)
    if not named then
      return nil,
        failed(
          ('no terminal of this tab is called "%s", so nothing was read (terminals: %s; shared: %s).'):format(
            name,
            names_of(terminals),
            names_of(shared)
          )
        )
    end
    if not named.is_shared then
      return nil,
        failed(
          ('the terminal "%s" is not shared with you, so nothing of it was read.'):format(name)
            .. (' Ask the user to share it: %s.'):format(HOW_TO_SHARE)
        )
    end
    return named
  end
  if #shared > 1 then
    return nil,
      failed(
        ('several terminals of this tab are shared with you (%s), so nothing was read:'):format(
          names_of(shared)
        ) .. ' pass `terminal` with the name of the one to read.'
      )
  end
  if #shared == 0 then
    return nil,
      failed(
        ('no terminal of this tab is shared with you, so nothing was read (terminals: %s).'):format(
          names_of(terminals)
        ) .. (' Ask the user to share the one to read: %s.'):format(HOW_TO_SHARE)
      )
  end
  return shared[1]
end

--- Reads the shell terminal of `tab` a `terminal_output` call names, once
--- the user shared it (`terminal_to_read()`), as `run_output` reads a
--- process: the lines the call asks for (`aineo.run`'s `read_lines()`),
--- under a header with the terminal's name, its state and the number of
--- lines in all (`aineo.entry.run_tools`' `describe_output()`). A pattern
--- that is no regex, or whose matching runs out of time, is answered as an
--- error saying why.
---
---@param tab aineo.entry.SharedTerminalsTab
---@param arguments table the call's arguments
---@return aineo.entry.ReadToolAnswer
local function terminal_output(tab, arguments)
  local terminal, refusal = terminal_to_read(tab, arguments.terminal)
  if not terminal then
    return refusal
  end
  local lines = vim.api.nvim_buf_get_lines(terminal.buffer, 0, -1, false)
  local selection, failure = require('aineo.run').read_lines(lines, arguments)
  if not selection then
    return failed(failure)
  end
  selection.state = terminal.state
  return done(run_tools.describe_output(terminal.name, selection, arguments.after_line))
end

--- What each read tool does for a tab, by the tool.
---@type table<string, fun(tab: aineo.entry.SharedTerminalsTab, arguments: table, context: aineo.entry.ReadToolsContext): aineo.entry.ReadToolAnswer>
local HANDLERS = {
  terminal_output = terminal_output,
  buffers = buffer_tools.buffers,
  buffer_read = buffer_tools.buffer_read,
}

--- The read tools that read the editor's buffers, which the user may turn
--- off (`mcp.read_buffers`).
local BUFFER_TOOLS = { buffers = true, buffer_read = true }

--- Whether `tool` is a read tool this file does the calls of.
---
---@param tool string
---@return boolean
function M.handles(tool)
  return HANDLERS[tool] ~= nil
end

--- Does for `tab` what the call `read_call` of a read tool asks, and
--- answers with the words for the agent and whether they are an error. A
--- buffer tool reads nothing while `context` says the user turned reading
--- buffers off, whatever the report server listed when Claude Code started.
---
---@param tab aineo.entry.SharedTerminalsTab
---@param read_call aineo.mcp.RunCall
---@param context aineo.entry.ReadToolsContext
---@return aineo.entry.ReadToolAnswer
function M.call(tab, read_call, context)
  if BUFFER_TOOLS[read_call.tool] and not context.read_buffers then
    return failed(
      'the user turned reading buffers off (mcp.read_buffers is false), so nothing was read'
    )
  end
  return HANDLERS[read_call.tool](tab, read_call.arguments, context)
end

return M
