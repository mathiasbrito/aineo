--- The autocommands the explorer follows the editor by: when it draws
--- again for a buffer's unsaved edits, its writes and the diagnostics.

local M = {}

--- One autocommand to register: the events it listens to and, for
--- `OptionSet`, the option it matches.
---@class aineo.explorer.EditorWatch
---@field events string[]
---@field pattern? string

--- The event the editor fires as a buffer gains or loses unsaved edits,
--- removed from the editor after Neovim 0.12.
local BUFFER_MODIFIED_EVENT = 'BufModifiedSet'

--- What the explorer listens to, as the editor offers it. Where the editor
--- has `BufModifiedSet`, that event tells of the unsaved edits. Where it has
--- not, the `modified` option's `OptionSet` does, and the changes of the
--- text stand in for it, since `OptionSet` does not fire for every edit.
---
---@param event_exists fun(event: string): boolean whether the editor has the event
---@return aineo.explorer.EditorWatch[]
function M.watches(event_exists)
  if event_exists(BUFFER_MODIFIED_EVENT) then
    return { { events = { BUFFER_MODIFIED_EVENT, 'BufWritePost', 'DiagnosticChanged' } } }
  end
  return {
    { events = { 'OptionSet' }, pattern = 'modified' },
    { events = { 'TextChanged', 'TextChangedI', 'BufWritePost', 'DiagnosticChanged' } },
  }
end

return M
