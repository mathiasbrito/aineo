local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local default = dofile('tests/helpers/office_default.lua')
local office_pack = require('aineo.office_pack')
local office_host = dofile('tests/helpers/office_host.lua')

--- A room wide and tall enough for the whole of the default plan.
local ROOM = { 260, 80 }

--- The rows the status list takes of the bottom of the window.
local LIST_ROWS = 5

--- The colour the tests give the mouse: no piece of the default pack is drawn
--- in it.
local MOUSE_COLOUR = '#00ff80'

--- The default pack, its mouse in `MOUSE_COLOUR`, with only the activities of
--- random life `wanted` names left of the agents', the cat's and the mouse's.
---
---@param wanted string[]
---@return aineo.office_pack.Pack
local function pack_with_life(wanted)
  local pack = default.load_pack()
  pack.mouse.colours = { MOUSE_COLOUR }
  for name, activity in pairs(pack.activities) do
    if activity.during and not vim.list_contains(wanted, name) then
      pack.activities[name] = nil
    end
  end
  return pack
end

--- The cell of the plan's first spot named `name`, in `ROOM`.
---
---@param pack aineo.office_pack.Pack
---@param name string
---@return aineo.tests.Spot
local function spot_of(pack, name)
  return default.spots(pack, ROOM[1], ROOM[2] - LIST_ROWS)[name][1]
end

--- Where the mouse is seen over `seconds` of an office with no agent, looked
--- at every half second: `inside` when no pixel of it shows, `in the hole`
--- when it shows no lower than the hole's cell, `out` when it shows on the
--- floor below; and whether it was seen inside after it was first seen out.
---
---@param pack aineo.office_pack.Pack
---@param seconds number
---@return table<string, true> seen
---@return boolean back_in
local function where_the_mouse_is_seen(pack, seconds)
  local hole = spot_of(pack, 'mouse_hole')
  local lowest_in_the_hole = 2 * hole.row + 1
  local stage = default.stage(pack, ROOM[1], ROOM[2])
  local seen, been_out, back_in = {}, false, false
  for step = 0, seconds * 2 do
    stage.advance({}, step / 2)
    local place = default.where_is(default.pixels(stage.picture(), ROOM[1]), MOUSE_COLOUR)
    local where = not place and 'inside'
      or place.bottom <= lowest_in_the_hole and 'in the hole'
      or 'out'
    seen[where] = true
    been_out = been_out or where == 'out'
    back_in = back_in or (been_out and where ~= 'out')
  end
  return seen, back_in
end

local T = MiniTest.new_set()

T['the default office'] = MiniTest.new_set()

T['the default office']['has a mouse hole in the foot of its wall, dark inside'] = function()
  local pack = pack_with_life({ 'stay_in_the_hole' })
  local hole = spot_of(pack, 'mouse_hole')
  local stage = default.stage(pack, ROOM[1], ROOM[2])

  stage.advance({}, 0)

  local pixels = default.pixels(stage.picture(), ROOM[1])
  eq(default.pixel_at(pixels, hole.column + 2, 2 * hole.row), pack.colours.shadow:sub(2))
end

T['the default office']['has a mouse that peeks out of its hole, ventures out, and goes back in'] = function()
  local pack =
    pack_with_life({ 'stay_in_the_hole', 'peek_out_of_the_hole', 'venture_out_of_the_hole' })

  local seen, back_in = where_the_mouse_is_seen(pack, 300)

  eq({ seen, back_in }, { { inside = true, ['in the hole'] = true, out = true }, true })
end

--- The lines of `lines` after the one that is `heading`, up to the next line
--- that is not indented.
---
---@param lines string[]
---@param heading string
---@return string[]
local function section(lines, heading)
  local found, taken = false, {}
  for _, line in ipairs(lines) do
    if found and not vim.startswith(line, '  ') then
      break
    end
    if found then
      table.insert(taken, line)
    end
    found = found or line == heading
  end
  return taken
end

T['the states listing'] = MiniTest.new_set()

T['the states listing']['tells the mouse’s own life, and what the cat and the agents do about it'] = function()
  local lines = office_pack.describe_states(default.load_pack())

  eq({
    section(lines, 'The mouse, at home in mouse_hole, in a life of its own:'),
    section(lines, 'The cat, in a life of its own:')[12],
    section(lines, 'The agent:'),
  }, {
    {
      '  peek_out_of_the_hole: The mouse peeks out of its hole for a few seconds, still inside it.',
      '  stay_in_the_hole: The mouse stays deep in its hole, out of sight.',
      '  venture_out_of_the_hole: The mouse peeks out, scurries a little way onto the floor, sniffs, nibbles a crumb, and goes back in.',
    },
    '  chases the mouse within 20 cells: chase_the_mouse: The cat, awake, sees the mouse out of its hole, chases it back in at a run, and sits at the hole staring at it. The mouse plays run_back_into_the_hole: The mouse, chased by the cat, runs back into its hole and stays there a while.',
    {
      '  is scared of the mouse within 10 cells: run_from_the_mouse: Takes fright at the mouse come near, whatever it is doing, and runs away from it until the mouse is back in its hole; the status list still says what its state asks for.',
    },
  })
end

T['the space station'] = MiniTest.new_set()

T['the space station']['draws no mouse, its floor having no hole, and has no problem'] = function()
  local folders = vim.api.nvim_get_runtime_file('aineo-office', true)

  local pack = office_pack.load({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'space_station',
    folders = folders,
  })
  local told = office_pack.check({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'space_station',
    folders = folders,
  })

  eq({ pack.mouse, told }, { nil, {} })
end

return T
