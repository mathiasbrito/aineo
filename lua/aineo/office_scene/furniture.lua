--- The pieces the floor plan places, as items to paint: walls' decoration,
--- desks, doors and the rest, stretched to the width the plan draws them. A
--- piece with `in_use` art shows it while a character is at the piece's spot,
--- and a piece laid on the floor is under everything that stands on it.

local items = require('aineo.office_scene.items')
local live_pieces = require('aineo.office_scene.live_pieces')
local monitor_notes = require('aineo.office_scene.monitor_notes')
local poses = require('aineo.office_scene.poses')
local stretch = require('aineo.office_scene.stretch')

local M = {}

--- The depth of a piece laid on the floor: above no cell of the canvas.
local ON_THE_FLOOR = -1

--- Whether any row of `piece`, placed with its anchor on the cell row `row`,
--- lies on a canvas `height` cells tall.
---
---@param piece aineo.office_pack.Piece
---@param row integer
---@param height integer
---@return boolean
local function is_on_canvas(piece, row, height)
  local top = 2 * row + 1 - piece.anchor.row
  return top < 2 * height and top + piece.height > 0
end

--- The character that uses the placed piece: one at the spot it is used from,
--- standing on it or walking over it; for a piece used once, only one that has
--- come to rest there.
---
---@param placed aineo.office_scene.PlacedPiece
---@param characters aineo.office_scene.Character[]
---@return aineo.office_scene.Character|nil
local function user_of(placed, characters)
  local spot = placed.used_at
  if not spot then
    return nil
  end
  return vim.iter(characters):find(function(character)
    return items.round(character.column) == spot.column
      and items.round(character.row) == spot.row
      and (not placed.in_use_once or character.rests_at ~= nil)
  end)
end

--- The piece to draw for `placed`: its `in_use` art while it is in use, its
--- own otherwise, stretched to the width the plan draws it; and the frame of
--- it to draw: that of the pack's clock, or, for a piece used once, the one
--- reached since the user came to rest at its spot, the last one held.
---
---@param drawing aineo.office_scene.Drawing
---@param placed aineo.office_scene.PlacedPiece
---@return aineo.office_pack.Piece|nil piece
---@return integer frame
local function piece_shown(drawing, placed)
  local user = user_of(placed, drawing.characters)
  local piece = drawing.pack.pieces[user and placed.in_use or placed.piece]
  if not piece then
    return nil, 1
  end
  local frame = items.frame_after(piece, drawing.now)
  if user and placed.in_use_once then
    frame = items.frame_played_once_after(piece, drawing.now - user.rests_since)
  end
  if placed.columns then
    return stretch.to_width(piece, placed.columns), frame
  end
  return piece, frame
end

--- Paints what the pose of the agent who owns the monitor `placed` says the
--- screen shows, into the monitor's screen area only.
---
---@param canvas aineo.office_scene.Canvas
---@param drawing aineo.office_scene.Drawing
---@param placed aineo.office_scene.PlacedPiece
---@param monitor aineo.office_pack.Piece the art the monitor is drawn in
local function paint_screen(canvas, drawing, placed, monitor)
  local area = monitor.areas.screen
  local owner = vim.iter(drawing.characters):find(function(character)
    return character.desk ~= nil and character.desk == placed.owner_place
  end)
  local pose = owner and poses.of(drawing.pack, owner)
  local content = pose and pose.screen and drawing.pack.pieces[pose.screen]
  if not (area and content) then
    return
  end
  local left = placed.column - monitor.anchor.column + area.column
  local top = 2 * placed.row + 1 - monitor.anchor.row + area.row
  canvas.paint_art(content, {
    frame = items.frame_after(content, math.max(0, drawing.now - owner.pose_since)),
    column = left + content.anchor.column,
    row = top + content.anchor.row,
    colours = drawing.pack.colours,
    clip = items.common_to(
      { column = left, row = top, width = area.width, height = area.height },
      items.plan_area(drawing)
    ),
  })
end

--- The items for the pieces the plan places that lie on the canvas.
---
---@param canvas aineo.office_scene.Canvas
---@param drawing aineo.office_scene.Drawing
---@return aineo.office_scene.Item[]
function M.items(canvas, drawing)
  local made = {}
  for _, placed in ipairs(drawing.layout.pieces) do
    local piece, frame = piece_shown(drawing, placed)
    if piece and is_on_canvas(piece, placed.row, drawing.plan_height) then
      table.insert(made, {
        depth = placed.walk_over and ON_THE_FLOOR or 2 * placed.row + 1,
        rank = placed.walk_over and items.RANK.on_the_floor or items.RANK.piece,
        paint = function()
          canvas.paint_art(piece, {
            frame = frame,
            column = placed.column,
            row = 2 * placed.row + 1,
            colours = drawing.pack.colours,
            clip = items.plan_area(drawing),
          })
          paint_screen(canvas, drawing, placed, piece)
          monitor_notes.paint(canvas, drawing, placed, piece)
          live_pieces.paint(canvas, drawing, placed, piece)
        end,
      })
    end
  end
  return made
end

return M
