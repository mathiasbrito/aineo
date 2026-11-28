--- A character that follows another on the move: the cat that trails
--- someone walking, or one that chases the character it chases.

local durations = require('aineo.office_scene.durations')
local encounters = require('aineo.office_scene.encounters')
local holding = require('aineo.office_scene.holding')
local paths = require('aineo.office_scene.paths')
local walking = require('aineo.office_scene.walking')

local M = {}

--- What a step's `follow` can name: the nearest character on the move, and
--- the one its character chases (`encounters.lua`).
M.SOMEONE_WALKING = 'someone_walking'
M.THE_ONE_IT_CHASES = 'the_one_it_chases'

--- Whether `step` has its character follow someone on the move.
---
---@param step table
---@return boolean
function M.is_followed_by(step)
  return step.follow == M.SOMEONE_WALKING or step.follow == M.THE_ONE_IT_CHASES
end

--- The character on the move that is nearest to `performer`, other than it;
--- none for a performer that has no place on the plan yet, which has no
--- distance to anyone.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
---@return aineo.office_scene.Performer|nil
function M.nearest_walker(context, performer)
  if not performer.column then
    return nil
  end
  local nearest, nearest_distance = nil, math.huge
  for _, group in ipairs({ context.agents, context.animals }) do
    for _, other in ipairs(group) do
      if other ~= performer and other.column and #other.path > 0 then
        local distance = math.abs(other.column - performer.column)
          + math.abs(other.row - performer.row)
        if distance < nearest_distance then
          nearest, nearest_distance = other, distance
        end
      end
    end
  end
  return nearest
end

--- The character out on the floor, of a kind `performer` chases, that is
--- nearest to it; none when no such character is out, or the performer has
--- no place on the plan yet.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
---@return aineo.office_scene.Performer|nil
local function nearest_to_chase(context, performer)
  local chases = context.pack[performer.kind].chases
  if not performer.column then
    return nil
  end
  local nearest, nearest_distance = nil, math.huge
  for _, group in ipairs({ context.agents, context.animals }) do
    for _, other in ipairs(group) do
      if other ~= performer and chases[other.kind] and encounters.is_out(context, other) then
        local distance = math.abs(other.column - performer.column)
          + math.abs(other.row - performer.row)
        if distance < nearest_distance then
          nearest, nearest_distance = other, distance
        end
      end
    end
  end
  return nearest
end

--- The character `performer` follows in `step`: the nearest on the move, or
--- the one it chases while that one is in the office, or, when it has begun
--- to chase no one, the nearest one out on the floor of a kind it chases (as
--- when it is asked to chase, `director.update()`); none when there is no
--- such character.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
---@param step table
---@return aineo.office_scene.Performer|nil
function M.target_of(context, performer, step)
  if step.follow == M.THE_ONE_IT_CHASES then
    local chased = performer.chasing
    if chased then
      return context.by_id[chased.id] == chased and chased or nil
    end
    return nearest_to_chase(context, performer)
  end
  return M.nearest_walker(context, performer)
end

--- Has the performer follow the character `step` names for the time of the
--- step; a performer with no one to follow has the step over at once.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
---@param step table
---@param time number
function M.start(context, performer, step, time)
  holding.let_go_of_spot(context, performer)
  local target = M.target_of(context, performer, step)
  performer.following = target
  performer.follows_a_chase = step.follow == M.THE_ONE_IT_CHASES
  performer.step_seconds = target and durations.seconds_of(step.for_seconds, context.random) or 0
  performer.arrived_at = time
  performer.effect = nil
  walking.begin(performer, time)
  performer.at_a_seat = false
end

--- Whether the one `performer` follows is done with: gone from the office;
--- for a chase, home again; otherwise, stopped.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
---@param target aineo.office_scene.Performer
---@return boolean
local function is_done_with(context, performer, target)
  if context.by_id[target.id] ~= target then
    return true
  end
  if performer.follows_a_chase then
    return not encounters.is_out(context, target)
  end
  return #target.path == 0
end

--- Has the performer that follows a character go the way to where it is now;
--- when that one is done with (`is_done_with()`), the performer's step is
--- over.
---
---@param context aineo.office_scene.DirectorContext
---@param performer aineo.office_scene.Performer
function M.chase(context, performer)
  local target = performer.following
  if not target then
    return
  end
  if is_done_with(context, performer, target) then
    performer.path = {}
    performer.arrived_at, performer.step_seconds = performer.clock, 0
    return
  end
  local route = paths.nearest(context.layout, {
    column = math.floor(performer.column + 0.5),
    row = math.floor(performer.row + 0.5),
  }, { { column = math.floor(target.column + 0.5), row = math.floor(target.row + 0.5) } })
  performer.path = route and route.path or {}
end

return M
