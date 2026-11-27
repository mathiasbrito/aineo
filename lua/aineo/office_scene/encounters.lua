--- What a character out on the floor does to the characters near it, as the
--- pack's characters say in `chases` and `scared_of`: one that chases its
--- kind, awake and within reach of it, plays the chase, and the one it chases
--- plays what the chase has it play; one scared of its kind and within reach
--- of it takes fright, whatever it is doing, until it is home again. Each is
--- an interlude the caller has the character play.
---
--- A character that lives in a spot (`lives_in`) is out of sight while it is
--- there: nothing reacts to it.

local performers = require('aineo.office_scene.performers')
local poses = require('aineo.office_scene.poses')
local reactions = require('aineo.office_scene.reactions')

local M = {}

local WANTED, RANDOM, INTERLUDE = performers.WANTED, performers.RANDOM, performers.INTERLUDE

---@class aineo.office_scene.Fright
---@field of aineo.office_scene.Performer the character that scared it
---@field within integer how near that one came: what it runs beyond
---@field activity_name string the activity it was playing when it took fright
---@field playing string how it was playing it: `WANTED`, `RANDOM` or `INTERLUDE`
---@field state string the state it was in
---@field wanted_name? string the activity its state, or a trigger, asked for

--- Whether `character` has taken fright and is not back yet.
---
---@param character aineo.office_scene.Performer
---@return boolean
function M.is_frightened(character)
  return character.fright ~= nil
end

--- Whether `character` is at home: it has come to rest in the spot its kind
--- lives in.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@return boolean
local function is_at_home(context, character)
  local home = context.pack[character.kind].lives_in
  return home ~= nil
    and character.spot ~= nil
    and character.spot.name == home
    and #character.path == 0
    and not character.following
end

--- Whether `character` is out on the floor, where the others see it: it has a
--- place on the plan and is not at home.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@return boolean
function M.is_out(context, character)
  return character.column ~= nil and not is_at_home(context, character)
end

--- Whether `character` notices what is around it: it holds no pose the pack
--- calls `asleep`.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@return boolean
local function is_awake(context, character)
  local pose = poses.of(context.pack, character)
  return not (pose and pose.asleep)
end

--- Everyone in the office: the agents, then the animals.
---
---@param context aineo.office_scene.DirectorContext
---@return aineo.office_scene.Performer[]
local function everyone(context)
  return vim.list_extend(vim.list_slice(context.agents), context.animals)
end

--- Has each character that chases the kind of `target`, awake, placed, not in
--- the middle of an interlude, and within reach of it, chase it from `time`:
--- it plays the chase, following `target`, and `target` plays what the chase
--- has it play, once, however many chase it.
---
---@param context aineo.office_scene.DirectorContext
---@param target aineo.office_scene.Performer
---@param time number
---@param make_play aineo.office_scene.MakePlay
local function chase(context, target, time, make_play)
  for _, chaser in ipairs(everyone(context)) do
    local reaction = context.pack[chaser.kind].chases[target.kind]
    if
      reaction
      and chaser ~= target
      and chaser.column
      and chaser.playing ~= INTERLUDE
      and is_awake(context, chaser)
      and reactions.is_within(chaser, target.column, target.row, reaction.within)
      and context.pack.activities[reaction.play]
    then
      local flight = reaction.the_one_chased_plays
      if flight and context.pack.activities[flight] and target.activity_name ~= flight then
        make_play(context, target, flight, INTERLUDE, time)
      end
      chaser.chasing = target
      make_play(context, chaser, reaction.play, INTERLUDE, time)
    end
  end
end

--- Has each character scared of the kind of `target`, placed, not frightened
--- already, and within reach of it, take fright at `time`, whatever it is
--- doing: it remembers what it was doing (`Fright`), and plays what the scare
--- says.
---
---@param context aineo.office_scene.DirectorContext
---@param target aineo.office_scene.Performer
---@param time number
---@param make_play aineo.office_scene.MakePlay
local function scare(context, target, time, make_play)
  for _, scared in ipairs(everyone(context)) do
    local reaction = context.pack[scared.kind].scared_of[target.kind]
    if
      reaction
      and scared ~= target
      and scared.column
      and not scared.fright
      and reactions.is_within(scared, target.column, target.row, reaction.within)
      and context.pack.activities[reaction.play]
    then
      scared.fright = {
        of = target,
        within = reaction.within,
        activity_name = scared.activity_name,
        playing = scared.playing,
        state = scared.state,
        wanted_name = scared.wanted_name,
      }
      make_play(context, scared, reaction.play, INTERLUDE, time)
    end
  end
end

--- Whether `character`, frightened, goes back to the activity it picked at
--- random before it took fright: it was playing one alone, and nothing it is
--- asked for has changed since.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@return boolean
local function resumes_its_own_life(context, character)
  local fright = character.fright
  local activity = context.pack.activities[fright.activity_name]
  return fright.playing == RANDOM
    and activity ~= nil
    and activity.players == 1
    and fright.state == character.state
    and fright.wanted_name == character.wanted_name
end

--- Has `character`, frightened, go back at `time` to what it was doing: the
--- activity of its own life it was playing, when nothing it is asked for has
--- changed; otherwise the activity it is asked for now, so that an agent
--- follows the state it is in by then. An animal asked for nothing goes on
--- with the activity it was playing. Does nothing for a character that is not
--- frightened.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@param time number
---@param play aineo.office_scene.MakePlay
---@return boolean went_back
function M.go_back(context, character, time, play)
  local fright = character.fright
  if not fright then
    return false
  end
  local resumes = resumes_its_own_life(context, character)
  character.fright = nil
  local wanted = character.wanted_name
  if not resumes and wanted and context.pack.activities[wanted] then
    play(context, character, wanted, WANTED, time)
  else
    play(context, character, fright.activity_name, RANDOM, time)
  end
  return true
end

--- Whether the one that scared `character` is home again, or gone.
---
---@param context aineo.office_scene.DirectorContext
---@param character aineo.office_scene.Performer
---@return boolean
local function is_safe_again(context, character)
  local scarer = character.fright.of
  return context.by_id[scarer.id] ~= scarer or not M.is_out(context, scarer)
end

--- Has the characters near each one out on the floor react to it at `time`,
--- as the pack's characters say; and each frightened one whose fright is home
--- again, or gone, go back to what it was doing (`go_back()`).
---
---@param context aineo.office_scene.DirectorContext
---@param time number
---@param make_play aineo.office_scene.MakePlay has a character play an interlude
function M.meet(context, time, make_play)
  for _, target in ipairs(everyone(context)) do
    if M.is_out(context, target) then
      chase(context, target, time, make_play)
      scare(context, target, time, make_play)
    end
  end
  for _, character in ipairs(everyone(context)) do
    if character.fright and is_safe_again(context, character) then
      M.go_back(context, character, time, make_play)
    end
  end
end

return M
