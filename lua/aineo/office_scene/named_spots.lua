--- The spots a step's `at` names: the spots of the plan's legend, and the
--- places aineo knows by name without a legend.
---
--- The spot called `desk` is each agent's own: the agent with the first desk
--- (`seating.lua`) has the first desk of the plan, the agent with the second
--- desk the second; a subagent with no desk has none until it is given one,
--- the main agent with no desk goes to a desk no agent has, else to the desk
--- of an idle agent away from it, and a cat, which has no place, has none.
--- `anywhere` is a floor cell at random; `an_empty_desk` a desk no agent has;
--- `an_idle_agents_desk` the desk of another agent in the state `idle`;
--- `next_to_an_agent` a cell beside another agent who stands still,
--- `next_to_the_cat` a cell beside a cat that stands still,
--- `next_to_the_one_it_chases` a cell beside the one the character last
--- chased, standing still;
--- `a_subagents_screen` the plan's spots of that name that face the desks of
--- the subagents, and `its_desks_end` the one that faces the agent's own desk;
--- `away_from_what_scared_it` a floor cell just out of reach of what scared a
--- character that has taken fright (`encounters.lua`).
--- A thing
--- that lies on the floor is a spot of its own name. Any other name is every
--- spot of the name, and the character may go to the ones no
--- other character has taken.

local roles = require('aineo.office_scene.roles')

local M = {}

--- The name of the spots that belong to one agent each.
local OWN_DESK = 'desk'

--- The name of the spot that belongs to one agent each, for the director.
M.OWN_DESK = OWN_DESK

--- The name of the spots beside the desks, where an agent that has to leave a
--- desk it does not own steps aside to.
M.BESIDE_DESK = 'beside_desk'

--- The name of a floor cell drawn at random when a character goes there.
M.ANYWHERE = 'anywhere'

--- The name of the spot where the characters that arrive come in.
M.ENTRANCE = 'door'

--- The name of the cells beside agents.
local NEXT_TO_AN_AGENT = 'next_to_an_agent'

--- The name of the cells beside cats.
local NEXT_TO_THE_CAT = 'next_to_the_cat'

--- The kind of the animals `next_to_the_cat` is beside.
local CAT = 'cat'

--- The name of the cells beside the one a character chased.
local NEXT_TO_THE_ONE_IT_CHASES = 'next_to_the_one_it_chases'

--- The name of the cells a character that has taken fright runs to.
local AWAY_FROM_WHAT_SCARED_IT = 'away_from_what_scared_it'

---@class aineo.office_scene.SpotChoice
---@field open aineo.office_scene.Spot[] the spots the character may go to
---@field any boolean whether the plan has a spot of the name, taken or not

---@class aineo.office_scene.SpotAvailability
---@field free integer how many spots the character may go to
---@field any boolean whether the plan has a spot of the name, taken or not

---@class aineo.office_scene.SpotWorld
---@field layout aineo.office_scene.FloorLayout
---@field taken table<aineo.office_scene.Spot, string> the id of the character that has each spot taken
---@field random fun(): number a number from 0 up to, not including, 1
---@field things aineo.office_scene.Things what lies on the floor
---@field agents { id: string, place: integer, desk?: integer, state: string, column?: number, row?: number, path: aineo.office_scene.Cell[] }[] the agents
---@field animals? { id: string, kind: string, column?: number, row?: number, path: aineo.office_scene.Cell[] }[] the animals: the cats, the mice

---@type table<aineo.office_scene.FloorLayout, integer[]>
local walkable_keys_of = setmetatable({}, { __mode = 'k' })

--- The cells characters walk on in `layout`, as `row * width + column`, in
--- increasing order so that a random source picks the same cell on every run.
---
---@param layout aineo.office_scene.FloorLayout
---@return integer[]
local function walkable_keys(layout)
  if not walkable_keys_of[layout] then
    local keys = vim.tbl_keys(layout.walkable_cells)
    table.sort(keys)
    walkable_keys_of[layout] = keys
  end
  return walkable_keys_of[layout]
end

--- The cells, as `row * width + column`, the characters stand on.
---
---@param world aineo.office_scene.SpotWorld
---@return table<integer, true>
local function cells_characters_stand_on(world)
  local occupied = {}
  for _, group in ipairs({ world.agents, world.animals or {} }) do
    for _, other in ipairs(group) do
      if other.column then
        local column, row = math.floor(other.column + 0.5), math.floor(other.row + 0.5)
        occupied[row * world.layout.width + column] = true
      end
    end
  end
  return occupied
end

--- The first of `keys`, from the one at `index` on and round again, that is
--- not in `occupied`; nil when all are.
---
---@param keys integer[]
---@param index integer
---@param occupied table<integer, true>
---@return integer|nil
local function first_free_key_from(keys, index, occupied)
  for offset = 0, #keys - 1 do
    local key = keys[(index - 1 + offset) % #keys + 1]
    if not occupied[key] then
      return key
    end
  end
  return nil
end

--- A spot on a floor cell that is no spot of the plan.
---
---@param name string
---@param key integer the cell as `row * width + column`
---@param width integer
---@return aineo.office_scene.Spot
local function spot_on_cell(name, key, width)
  return {
    name = name,
    number = 1,
    order = 0,
    column = key % width,
    row = math.floor(key / width),
    sitting = false,
    facing = 'right',
  }
end

--- The floor cell the random source picks, or the first one after it that is
--- not in `avoided`, as the one open spot; no spot, and no number drawn, when
--- all are avoided.
---
---@param world aineo.office_scene.SpotWorld
---@param avoided table<integer, true> cells as `row * width + column`
---@return aineo.office_scene.SpotChoice
local function floor_cell_choice(world, avoided)
  local keys = walkable_keys(world.layout)
  if not first_free_key_from(keys, 1, avoided) then
    return { open = {}, any = false }
  end
  local drawn = math.floor(world.random() * #keys) + 1
  local key = first_free_key_from(keys, drawn, avoided)
  return { open = { spot_on_cell(M.ANYWHERE, key, world.layout.width) }, any = true }
end

--- The floor cell, of those not in `avoided`, nearest the first spot of the
--- name `anchor_name`, counting cells across and down; the cell the random
--- source picks when the plan has no such spot. No spot when all are avoided.
---
---@param world aineo.office_scene.SpotWorld
---@param avoided table<integer, true> cells as `row * width + column`
---@param anchor_name string
---@return aineo.office_scene.SpotChoice
local function free_floor_cell_nearest(world, avoided, anchor_name)
  local anchor = (world.layout.spots[anchor_name] or {})[1]
  if not anchor then
    return floor_cell_choice(world, avoided)
  end
  local width = world.layout.width
  local nearest_key, fewest_cells = nil, math.huge
  for _, key in ipairs(walkable_keys(world.layout)) do
    local cells = math.abs(key % width - anchor.column)
      + math.abs(math.floor(key / width) - anchor.row)
    if not avoided[key] and cells < fewest_cells then
      nearest_key, fewest_cells = key, cells
    end
  end
  if not nearest_key then
    return { open = {}, any = false }
  end
  return { open = { spot_on_cell(M.ANYWHERE, nearest_key, width) }, any = true }
end

--- The desks of the plan no agent has.
---
---@param world aineo.office_scene.SpotWorld
---@return aineo.office_scene.Spot[]
local function empty_desks(world)
  local taken = {}
  for _, agent in ipairs(world.agents) do
    if agent.desk then
      taken[agent.desk] = true
    end
  end
  return vim.tbl_filter(function(desk)
    return not taken[desk.number]
  end, world.layout.spots[OWN_DESK] or {})
end

--- The desks of the agents, other than `character`, that are idle.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string }
---@return aineo.office_scene.Spot[]
local function idle_agents_desks(world, character)
  local desks = world.layout.spots[OWN_DESK] or {}
  local found = {}
  for _, agent in ipairs(world.agents) do
    if agent.id ~= character.id and roles.is_idle(agent) and agent.desk and desks[agent.desk] then
      table.insert(found, desks[agent.desk])
    end
  end
  return found
end

--- The cells beside the `beside` characters, other than `character`, who
--- stand still, each facing the one it is beside.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string }
---@param beside { id: string, column?: number, row?: number, path: aineo.office_scene.Cell[] }[]
---@param name string the name of the spots found
---@return aineo.office_scene.Spot[]
local function cells_beside(world, character, beside, name)
  local layout, found = world.layout, {}
  for _, other in ipairs(beside) do
    if other.id ~= character.id and other.column and #other.path == 0 then
      local column, row = math.floor(other.column + 0.5), math.floor(other.row + 0.5)
      for _, across in ipairs({ -1, 1 }) do
        if layout.is_walkable(column + across, row) then
          local spot = spot_on_cell(name, row * layout.width + column + across, layout.width)
          spot.facing = across < 0 and 'right' or 'left'
          spot.beside = other.id
          table.insert(found, spot)
        end
      end
    end
  end
  return found
end

--- The cells beside agents, other than `character`, who stand still.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string }
---@return aineo.office_scene.Spot[]
local function cells_beside_agents(world, character)
  return cells_beside(world, character, world.agents, NEXT_TO_AN_AGENT)
end

--- The cells beside cats that stand still.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string }
---@return aineo.office_scene.Spot[]
local function cells_beside_cats(world, character)
  local cats = vim.tbl_filter(function(animal)
    return animal.kind == CAT
  end, world.animals or {})
  return cells_beside(world, character, cats, NEXT_TO_THE_CAT)
end

--- The cells, as `row * width + column`, that characters other than
--- `character` hold: the cell each one that stands still is on, and the
--- cell each one that walks is going to.
---
---@param world aineo.office_scene.SpotWorld
---@param character table
---@return table<integer, true>
local function cells_others_hold(world, character)
  local held = {}
  for _, group in ipairs({ world.agents, world.animals or {} }) do
    for _, other in ipairs(group) do
      if other ~= character and other.column then
        local last = other.path[#other.path]
        local column = last and last.column or math.floor(other.column + 0.5)
        local row = last and last.row or math.floor(other.row + 0.5)
        held[row * world.layout.width + column] = true
      end
    end
  end
  return held
end

--- How many cells beyond the reach of what scared it a character that takes
--- fright keeps at least, and how many more it may run.
local FLEE_ROOM = 2
local FLEE_MARGIN = 3

--- The offsets across, from the cell of what scared a character, of the
--- cells of the row `down` rows from it that are further than `inner` cells
--- from it and no further than `outer`, counted in a straight line: the
--- nearest first, each to the right before its mirror to the left.
---
---@param inner integer
---@param outer integer
---@param down integer
---@return integer[]
local function ring_offsets(inner, outer, down)
  local farthest = math.floor(math.sqrt(outer * outer - down * down))
  local inside = inner * inner - down * down
  local nearest = inside >= 0 and math.floor(math.sqrt(inside)) + 1 or 0
  local offsets = {}
  for across = nearest, farthest do
    table.insert(offsets, across)
    if across > 0 then
      table.insert(offsets, -across)
    end
  end
  return offsets
end

--- The floor cells, other than those other characters hold, out of the reach
--- of what scared `character`: further from it than its reach and `FLEE_ROOM`
--- cells more, by `FLEE_MARGIN` cells at most, counted in a straight line;
--- each faces the one that scared it. None for a character that has not taken
--- fright.
---
---@param world aineo.office_scene.SpotWorld
---@param character table
---@return aineo.office_scene.Spot[]
local function cells_away_from_what_scared_it(world, character)
  local fright = character.fright
  if not (fright and fright.of.column) then
    return {}
  end
  local layout, held = world.layout, cells_others_hold(world, character)
  local from_column, from_row = math.floor(fright.of.column + 0.5), math.floor(fright.of.row + 0.5)
  local inner = fright.within + FLEE_ROOM
  local outer = inner + FLEE_MARGIN
  local found = {}
  for down = -outer, outer do
    for _, across in ipairs(ring_offsets(inner, outer, down)) do
      local column, row = from_column + across, from_row + down
      local key = row * layout.width + column
      if layout.is_walkable(column, row) and not held[key] then
        local spot = spot_on_cell(AWAY_FROM_WHAT_SCARED_IT, key, layout.width)
        spot.facing = across < 0 and 'right' or 'left'
        table.insert(found, spot)
      end
    end
  end
  return found
end

--- The cells beside the one `character` last chased (`encounters.lua`),
--- when that one stands still; none for a character that has chased no one.
---
---@param world aineo.office_scene.SpotWorld
---@param character table
---@return aineo.office_scene.Spot[]
local function cells_beside_the_one_it_chases(world, character)
  if not character.chasing then
    return {}
  end
  return cells_beside(world, character, { character.chasing }, NEXT_TO_THE_ONE_IT_CHASES)
end

--- The spot `beside_desk` nearest to `desk`, counting cells across and down;
--- nil when the plan has none.
---
---@param world aineo.office_scene.SpotWorld
---@param desk aineo.office_scene.Spot
---@return aineo.office_scene.Spot|nil
local function spot_beside_the_desk(world, desk)
  local nearest, fewest_cells = nil, math.huge
  for _, spot in ipairs(world.layout.spots[M.BESIDE_DESK] or {}) do
    local cells = math.abs(desk.column - spot.column) + math.abs(desk.row - spot.row)
    if cells < fewest_cells then
      nearest, fewest_cells = spot, cells
    end
  end
  return nearest
end

--- The spot of the plan named `name` that belongs to `desk`: the nearest on
--- the desk's row that faces it, a spot that faces left having the desk on
--- its left and one that faces right having it on its right. Nil when the
--- plan has none for the desk, as when the window cuts the row short of it;
--- when the plan has none of the name at all, the spot beside the desk.
---
---@param world aineo.office_scene.SpotWorld
---@param name string
---@param desk aineo.office_scene.Spot
---@return aineo.office_scene.Spot|nil
local function spot_facing_the_desk(world, name, desk)
  if not world.layout.spots[name] then
    return spot_beside_the_desk(world, desk)
  end
  local nearest, nearest_distance = nil, math.huge
  for _, spot in ipairs(world.layout.spots[name] or {}) do
    local across = desk.column - spot.column
    local faces_it = (spot.facing == 'left' and across < 0)
      or (spot.facing == 'right' and across > 0)
    if spot.row == desk.row and faces_it and math.abs(across) < nearest_distance then
      nearest, nearest_distance = spot, math.abs(across)
    end
  end
  return nearest
end

--- The spot after `last` among `spots`, round again; the first when `last` is
--- none of them.
---
---@param spots aineo.office_scene.Spot[]
---@param last aineo.office_scene.Spot|nil
---@return aineo.office_scene.Spot
local function after(spots, last)
  for index, spot in ipairs(spots) do
    if spot == last then
      return spots[index % #spots + 1]
    end
  end
  return spots[1]
end

--- The spot named `a_subagents_screen` facing the desk of a subagent, the one
--- after the screen `character` last looked at, in the order of the agents:
--- where the screens of the subagents' desks are looked at from in turn.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string, last_rested_at?: table<string, aineo.office_scene.Spot> }
---@return aineo.office_scene.Spot[]
local function subagents_screens(world, character)
  local desks = world.layout.spots[OWN_DESK] or {}
  local found = {}
  for _, agent in ipairs(world.agents) do
    local desk = agent.desk and desks[agent.desk]
    local spot = desk
      and agent.id ~= character.id
      and roles.kind_of(agent) == 'subagent'
      and spot_facing_the_desk(world, 'a_subagents_screen', desk)
    if spot then
      table.insert(found, spot)
    end
  end
  if #found == 0 then
    return found
  end
  return { after(found, (character.last_rested_at or {}).a_subagents_screen) }
end

--- The spot named `its_desks_end` that faces the desk of `character`.
---
---@param world aineo.office_scene.SpotWorld
---@param character { desk?: integer }
---@return aineo.office_scene.Spot[]
local function end_of_its_desk(world, character)
  local desk = character.desk and (world.layout.spots[OWN_DESK] or {})[character.desk]
  local spot = desk and spot_facing_the_desk(world, 'its_desks_end', desk)
  return spot and { spot } or {}
end

--- The spots, besides the plan's own, that aineo knows by name, each found
--- from the state of the office.
---
---@type table<string, fun(world: aineo.office_scene.SpotWorld, character: table): aineo.office_scene.Spot[]>
local KNOWN_SPOTS = {
  a_subagents_screen = subagents_screens,
  an_empty_desk = empty_desks,
  an_idle_agents_desk = idle_agents_desks,
  its_desks_end = end_of_its_desk,
  next_to_an_agent = cells_beside_agents,
  next_to_the_cat = cells_beside_cats,
  away_from_what_scared_it = cells_away_from_what_scared_it,
  next_to_the_one_it_chases = cells_beside_the_one_it_chases,
}

--- The spots named `name`, whoever has them: those of the plan, and the
--- spots of the things of that name that lie on the floor.
---
---@param world aineo.office_scene.SpotWorld
---@param name string
---@param character table
---@return aineo.office_scene.Spot[]
local function spots_called(world, name, character)
  local known = KNOWN_SPOTS[name]
  if known then
    return known(world, character)
  end
  local called = vim.list_slice(world.layout.spots[name] or {})
  return vim.list_extend(called, world.things.spots_named(name))
end

--- Whether `character` may go to `spot`.
---
---@param world aineo.office_scene.SpotWorld
---@param spot aineo.office_scene.Spot
---@param character { id: string }
---@param even_if_taken boolean
---@return boolean
local function is_open(world, spot, character, even_if_taken)
  return even_if_taken or world.taken[spot] == nil or world.taken[spot] == character.id
end

--- Of `all`, the spots `character` may go to, and whether there are any.
---
---@param world aineo.office_scene.SpotWorld
---@param all aineo.office_scene.Spot[]
---@param character { id: string }
---@param even_if_taken boolean
---@return aineo.office_scene.SpotChoice
local function open_spots_choice(world, all, character, even_if_taken)
  local open = vim.tbl_filter(function(spot)
    return is_open(world, spot, character, even_if_taken)
  end, all)
  return { open = open, any = #all > 0 }
end

--- The desk `character` goes to: its own, the desk of its number; for a
--- subagent with no desk, which waits for one, none; for the main agent with
--- no desk the plan has, a desk no agent has that no other character is at,
--- else the desk of an idle agent away from it; none for a cat, which has no
--- place.
---
---@param world aineo.office_scene.SpotWorld
---@param character { id: string, place?: integer, desk?: integer }
---@param even_if_taken boolean
---@return aineo.office_scene.SpotChoice
local function desk_choice(world, character, even_if_taken)
  if not character.place then
    return { open = {}, any = false }
  end
  local desks = world.layout.spots[OWN_DESK] or {}
  local own = character.desk and desks[character.desk]
  if own then
    return { open = { own }, any = true }
  end
  if character.desk == nil and roles.kind_of(character) == 'subagent' then
    return { open = {}, any = #desks > 0 }
  end
  local empty = open_spots_choice(world, empty_desks(world), character, even_if_taken)
  if #empty.open > 0 then
    return { open = empty.open, any = #desks > 0 }
  end
  local idle_owners =
    open_spots_choice(world, idle_agents_desks(world, character), character, even_if_taken)
  return { open = idle_owners.open, any = #desks > 0 }
end

--- How many spots named `name` `character` may go to, and whether the plan
--- has any: what it takes to know whether a step can be played, drawing
--- nothing.
---
---@param world aineo.office_scene.SpotWorld
---@param name string
---@param character { id: string, place: integer }
---@param even_if_taken boolean whether the spots other characters have are open too
---@return aineo.office_scene.SpotAvailability
function M.availability(world, name, character, even_if_taken)
  if name == M.ANYWHERE then
    local cells = #walkable_keys(world.layout)
    return { free = cells, any = cells > 0 }
  end
  local choice = M.choose(world, name, character, even_if_taken)
  return { free = #choice.open, any = choice.any }
end

--- The floor cell, where no character stands, nearest the door: where a
--- character with no place yet goes whose step names a spot the plan lacks or
--- the other characters have taken. Without a door in the plan, the cell the
--- random source picks. None when a character stands on every floor cell.
---
---@param world aineo.office_scene.SpotWorld
---@return aineo.office_scene.SpotChoice
function M.choose_free_floor_cell(world)
  return free_floor_cell_nearest(world, cells_characters_stand_on(world), M.ENTRANCE)
end

--- The cells of the plan's spots, as `row * width + column`.
---
---@param layout aineo.office_scene.FloorLayout
---@return table<integer, true>
local function spot_cells(layout)
  local cells = {}
  for _, named in pairs(layout.spots) do
    for _, spot in ipairs(named) do
      cells[spot.row * layout.width + spot.column] = true
    end
  end
  return cells
end

--- Where `character`, placed and waiting for a spot, steps out of the way of
--- a character that holds the cell it is on (`cells_others_hold()`): the
--- floor cells that are no spot's and that no other character holds. Nil
--- when no other character holds its cell, and it waits where it is.
---
---@param world aineo.office_scene.SpotWorld
---@param character { column: number, row: number, path: aineo.office_scene.Cell[] }
---@return aineo.office_scene.SpotChoice|nil
function M.choose_cell_out_of_the_way(world, character)
  local width = world.layout.width
  local held = cells_others_hold(world, character)
  if not held[math.floor(character.row + 0.5) * width + math.floor(character.column + 0.5)] then
    return nil
  end
  local spots = spot_cells(world.layout)
  local open = {}
  for _, key in ipairs(walkable_keys(world.layout)) do
    if not held[key] and not spots[key] then
      table.insert(open, spot_on_cell(M.ANYWHERE, key, width))
    end
  end
  return { open = open, any = #open > 0 }
end

--- The spots named `name` that `character` may go to, and whether there are
--- any of the name. For `anywhere`, the one floor cell the random source
--- picks; for `desk`, the character's own, none for a subagent with no desk,
--- or, for the main agent with none the plan has, the free desks no agent
--- has, else those of idle agents away from them.
---
---@param world aineo.office_scene.SpotWorld
---@param name string
---@param character { id: string, place?: integer } an agent, which has a place, or a cat, which has none
---@param even_if_taken boolean whether the spots other characters have are open too
---@return aineo.office_scene.SpotChoice
function M.choose(world, name, character, even_if_taken)
  if name == M.ANYWHERE then
    return floor_cell_choice(world, {})
  end
  if name == OWN_DESK then
    return desk_choice(world, character, even_if_taken)
  end
  return open_spots_choice(world, spots_called(world, name, character), character, even_if_taken)
end

return M
