--- Which way the layout lies on the screen: in columns side by side
--- (horizontal), or in bands stacked from top to bottom (vertical), and the
--- edges of the screen Claude Code's terminal and the panes go to either way.

local side = require('aineo.layout.side')

local M = {}

---@alias aineo.layout.Orientation 'horizontal'|'vertical'

---@alias aineo.layout.OrientationSetting 'auto'|aineo.layout.Orientation

---@alias aineo.layout.Edge 'left'|'right'|'above'|'below'

--- The orientation the layout lies in until it is handed another.
---@type aineo.layout.OrientationSetting
M.DEFAULT = 'horizontal'

--- How many times taller than wide a cell of the screen is, about: what
--- turns a count of columns and lines into the screen's shape.
local CELL_HEIGHT_IN_WIDTHS = 2

--- Whether `value` is an orientation setting: `'auto'`, `'horizontal'` or
--- `'vertical'`.
---
---@param value any
---@return boolean
function M.is_setting(value)
  return value == 'auto' or value == 'horizontal' or value == 'vertical'
end

--- The orientation `setting` lays the layout out in on a screen of
--- `screen.columns` by `screen.lines` cells: the one it names, or for
--- `'auto'` vertical when the screen is taller than wide, its columns fewer
--- than its lines are tall in cell widths (`CELL_HEIGHT_IN_WIDTHS`), and
--- horizontal otherwise.
---
---@param setting aineo.layout.OrientationSetting
---@param screen { columns: integer, lines: integer }
---@return aineo.layout.Orientation
function M.resolve(setting, screen)
  if setting ~= 'auto' then
    return setting
  end
  if screen.columns < CELL_HEIGHT_IN_WIDTHS * screen.lines then
    return 'vertical'
  end
  return 'horizontal'
end

--- The edge of the screen Claude Code's terminal goes to in `orientation`
--- with Claude on `claude_side`: that side itself in horizontal; in
--- vertical the bottom for the side Claude takes by default
--- (`aineo.layout.side`'s `DEFAULT`), the top for the other.
---
---@param orientation aineo.layout.Orientation
---@param claude_side aineo.layout.Side
---@return aineo.layout.Edge
function M.claude_edge(orientation, claude_side)
  if orientation == 'horizontal' then
    return claude_side
  end
  return claude_side == side.DEFAULT and 'below' or 'above'
end

--- The edge of the screen across from `edge`, where the panes go when
--- Claude Code's terminal goes to `edge`, and the direction that splits a
--- window towards it.
---
---@param edge aineo.layout.Edge
---@return aineo.layout.Edge
function M.opposite(edge)
  if edge == 'above' then
    return 'below'
  end
  if edge == 'below' then
    return 'above'
  end
  return side.opposite(edge)
end

return M
