--- The note of the subagents that wait for a desk, having none: `+N more`, in
--- the colour of names, at the right edge of the last row of the plan, drawn
--- only when the plan is wide enough to hold it whole and none of the cells
--- it takes is wall or has a character on it.

local areas = require('aineo.office_scene.areas')
local items = require('aineo.office_scene.items')

local M = {}

--- The cells kept clear between the note and the right edge of the plan.
local MARGIN = 1

--- Whether the cells of `row` from `first` to `last` are free for the note:
--- none is wall, and no character stands on one.
---
---@param drawing aineo.office_scene.Drawing
---@param row integer from 0
---@param first integer from 0
---@param last integer
---@return boolean
local function cells_are_free(drawing, row, first, last)
  for column = first, last do
    if drawing.layout.is_wall(column, row) then
      return false
    end
  end
  return not vim.iter(drawing.characters):any(function(character)
    local column = items.round(character.column)
    return items.round(character.row) == row and column >= first and column <= last
  end)
end

--- Writes the note on the last row of the plan, when a subagent waits for a
--- desk and the note fits there.
---
---@param canvas aineo.office_scene.Canvas
---@param drawing aineo.office_scene.Drawing
function M.paint(canvas, drawing)
  if drawing.waiting_for_desks == 0 or drawing.plan_height == 0 then
    return
  end
  local note = ('+%d more'):format(drawing.waiting_for_desks)
  local column, row = drawing.width - MARGIN - #note, drawing.plan_height - 1
  if column < 0 or not cells_are_free(drawing, row, column, column + #note - 1) then
    return
  end
  areas.write_text_above_the_list(
    canvas,
    drawing,
    { column = column, row = row },
    note,
    { foreground = drawing.pack.text_colours.name }
  )
end

return M
