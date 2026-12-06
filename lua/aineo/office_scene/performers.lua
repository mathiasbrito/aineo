--- The performers of the office: the agents and the animals — the cats, the
--- mice — each a character the director moves, with what it is doing.

local random_life = require('aineo.office_scene.random_life')
local roles = require('aineo.office_scene.roles')

local M = {}

--- The kinds of character that are agents; every other kind is an animal.
local AGENT_KINDS = { agent = true, subagent = true }

--- What a performer's activity is: the one its state asks for, one it
--- picked at random once that was over, or an interlude, which it plays
--- because of something that happened and after which it goes back to the one
--- its state asks for.
M.WANTED, M.RANDOM, M.INTERLUDE = 'wanted', 'random', 'interlude'

--- How many animals of one kind there are at most, whatever the pack asks
--- for.
local MOST_OF_A_KIND = 4

---@class aineo.office_scene.Character
---@field id string the agent's id
---@field kind string 'agent' for the main agent, 'subagent' for the others
---@field place? integer the agent's place among the agents, from 1, kept while it stays; none for an animal
---@field desk? integer the number of the agent's desk among the desks of the layout (`seating.lua`); none for an agent that has none, and for an animal
---@field colour_index integer which of its kind's colours it takes: its place for an agent, its number among its kind for an animal
---@field column number the cell column it is at, between cells while it walks
---@field row number the cell row its feet are at
---@field facing string 'left' or 'right'
---@field pose string the pose it holds
---@field pose_since number when it took the pose, on the stage's clock
---@field at_a_seat boolean whether it stands at a spot where characters sit
---@field walks_from? string the pose it held when it last began to walk
---@field rests_at? aineo.office_scene.Spot the spot it has come to rest at, until it walks again
---@field rests_since? number when it came to rest at that spot, on the stage's clock
---@field last_rested_at table<string, aineo.office_scene.Spot> the spot of each name it last came to rest at
---@field effect? string the effect its step names, shown in place of its pose's

---@class aineo.office_scene.Performer : aineo.office_scene.Character
---@field state string the state of the agent it is, as of the last update
---@field state_changed boolean whether the state changed in the last update
---@field wanted_name? string the activity its state, or a trigger, asks for; for an animal, the one it is asked to play (`director.update()`)
---@field plays_wanted_after_steps? boolean whether it goes on with the activity it plays until its last step is reached, and then plays `wanted_name`: its state changed to another that rests
---@field activity_name string
---@field activity table the activity it plays
---@field playing string `WANTED` when it plays the activity its state asks for, `RANDOM` when it plays one it picked at random, `INTERLUDE` when it plays one because of something that happened
---@field party? aineo.office_scene.Party the party it plays its activity in with others; none when it plays alone
---@field following? aineo.office_scene.Performer the character on the move it follows, until its step is over
---@field fright? aineo.office_scene.Fright what scared it and what it was doing then, from the moment it takes fright until it goes back
---@field follows_a_chase? boolean whether the one it follows is the one it chases, followed until it is home rather than until it stops
---@field chasing? aineo.office_scene.Performer the character it last began to chase, which a step that follows `the_one_it_chases` follows
---@field runs? boolean whether it runs on the way to its step's spot, or after the one it follows: its step `runs`
---@field displaces? string the id of the character that has the spot it is going to, which it takes from it on arriving
---@field cleaning? aineo.office_scene.LyingThing the thing it has gone to clean up
---@field looks_for_life_at? number when a performer whose activity is over looks again for an activity to pick; none when it is not waiting for one
---@field step_index integer the step it is on
---@field step_seconds? number how long the step lasts from its arrival; none when it lasts until the activity changes
---@field arrived_at? number when it arrived for the step; none while it walks or waits
---@field spot? aineo.office_scene.Spot the spot it has taken
---@field path aineo.office_scene.Cell[] the cells it has still to walk over, the next first
---@field clock number the time the character has been brought up to
---@field steps_begun integer how many steps it has begun in this update
---@field looks_again_at? number when an agent waiting for a spot looks for one again; none when it is not waiting
---@field stands_aside? boolean whether it has stepped aside beside a desk, standing, its step's desk taken back by its owner, until it finds a desk again or begins another step
---@field steps_out_of_the_way? boolean whether it walks, waiting for a spot, to a cell out of the way of a character that held the cell it was on, until it gets there, finds the spot or begins another step

--- Whether `character` is an agent, the main one or a subagent, and not an
--- animal.
---
---@param character { kind: string }
---@return boolean
function M.is_agent(character)
  return AGENT_KINDS[character.kind] == true
end

--- Whether `one` and `other` play together: both agents, or animals of one
--- kind.
---
---@param one { kind: string }
---@param other { kind: string }
---@return boolean
function M.are_of_a_company(one, other)
  return M.is_agent(one) == M.is_agent(other) and (M.is_agent(one) or one.kind == other.kind)
end

--- The lowest place no agent has.
---
---@param context aineo.office_scene.DirectorContext
---@return integer
local function lowest_free_place(context)
  local place = 1
  while context.places_taken[place] do
    place = place + 1
  end
  return place
end

--- A performer for `agent` that has no activity and no position yet, in the
--- lowest place no agent has.
---
---@param context aineo.office_scene.DirectorContext
---@param agent aineo.office_states.Agent
---@param now number
---@return aineo.office_scene.Performer
function M.new_agent(context, agent, now)
  local place = lowest_free_place(context)
  context.places_taken[place] = true
  return {
    id = agent.id,
    kind = roles.kind_of(agent),
    place = place,
    colour_index = place,
    clock = now,
    path = {},
    step_index = 1,
    steps_begun = 0,
    last_rested_at = {},
  }
end

--- The animals of the office, a performer for each: of each kind the
--- activities' `who` names, as many as the pack says, and none of a kind it
--- draws none of. The kinds come in the order of their names, so that a random
--- source draws for them in the same order on every run.
---
---@param context aineo.office_scene.DirectorContext
---@param now number
---@return aineo.office_scene.Performer[]
function M.new_animals(context, now)
  local animals = {}
  local kinds = vim.tbl_keys(context.lives.animals)
  table.sort(kinds)
  for _, kind in ipairs(kinds) do
    local looks = context.pack[kind]
    for number = 1, looks and math.min(looks.how_many, MOST_OF_A_KIND) or 0 do
      table.insert(animals, {
        id = kind .. number,
        kind = kind,
        colour_index = number,
        state = random_life.ALWAYS,
        playing = M.RANDOM,
        clock = now,
        path = {},
        step_index = 1,
        steps_begun = 0,
        last_rested_at = {},
      })
    end
  end
  return animals
end

return M
