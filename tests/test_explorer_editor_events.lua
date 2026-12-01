local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local editor_events = require('aineo.explorer.editor_events')

--- An event-exists predicate for an editor that has every event but `missing`.
---
---@param missing string
---@return fun(event: string): boolean
local function editor_without(missing)
  return function(event)
    return event ~= missing
  end
end

local T = MiniTest.new_set()

T['the autocommands the explorer follows the editor by'] = MiniTest.new_set()

T['the autocommands the explorer follows the editor by']['keep BufModifiedSet where the editor has it'] = function()
  eq(
    editor_events.watches(editor_without('none')),
    { { events = { 'BufModifiedSet', 'BufWritePost', 'DiagnosticChanged' } } }
  )
end

T['the autocommands the explorer follows the editor by']['follow the modified option and the text as it changes where BufModifiedSet is gone'] = function()
  eq(editor_events.watches(editor_without('BufModifiedSet')), {
    { events = { 'OptionSet' }, pattern = 'modified' },
    { events = { 'TextChanged', 'TextChangedI', 'BufWritePost', 'DiagnosticChanged' } },
  })
end

return T
