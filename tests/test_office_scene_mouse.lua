local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local scene = dofile('tests/helpers/office_scene.lua').new('office_scene_mouse')

--- The colour of the cat: the green of the piece `first`.
local GREEN = '#00ff00'

--- The colour of the mouse: the blue of the piece `right`.
local BLUE = '#0000ff'

--- The width of the aisle the cases play in, and its rows: floor nobody
--- walks on over the aisle, where what the characters show above their heads
--- is written.
local WIDTH, HEIGHT = 22, 2

--- The aisle: the mouse's hole at its left end, a crumb, a desk, a spot aside
--- and the cat's basket at its right end, and a wall after it.
local AISLE = '# plan\n \n ' .. (' '):rep(WIDTH) .. '\n h.w.......c.s.a.....n#\n'

local AISLE_LEGEND = {
  h = { spot = 'hole' },
  w = { spot = 'away' },
  c = { spot = 'crumb' },
  s = { spot = 'desk', sitting = true },
  a = { spot = 'aside' },
  n = { spot = 'basket' },
}

--- The mouse, one blue cell, living in the hole.
local MOUSE = {
  lives_in = 'hole',
  poses = { standing = { art = { 'right' } }, walking = { art = { 'right' } } },
}

--- The agents, one cell wide.
local AGENT = {
  colours = { scene.AGENT, scene.SECOND_AGENT },
  poses = {
    standing = { art = { 'person' } },
    walking = { art = { 'person' } },
    sitting = { art = { 'person' }, sitting = true },
  },
}

--- The cat, one green cell.
local CAT = {
  poses = {
    standing = { art = { 'first' } },
    walking = { art = { 'first' } },
    napping = { art = { 'first' }, asleep = true },
  },
}

--- The mouse's life: a second in the hole, out to the crumb for `seconds`,
--- and back in the hole for good.
---
---@param seconds number
---@return table activity
local function venture_for(seconds)
  return {
    who = 'mouse',
    during = { 'always' },
    steps = {
      { at = 'hole', for_seconds = 1 },
      { at = 'crumb', for_seconds = seconds },
      { at = 'hole' },
    },
  }
end

--- A stage of the aisle with `characters` (the agent's looks unless they say
--- otherwise) and `activities` over the agents' own: they stand aside and
--- work at the desk.
---
---@param characters table
---@param activities table
---@param size? integer[] the stage's columns and rows, the aisle's when not given
---@param random? fun(): number the random source, one that gives 0 every time when not given
---@return aineo.office_scene.Stage
local function aisle_stage(characters, activities, size, random)
  local pack = scene.people_pack(AISLE, AISLE_LEGEND, {
    characters = vim.tbl_extend('force', { agent = AGENT }, characters),
    activities = vim.tbl_extend('force', {
      stand = { steps = { { at = 'aside' } } },
      work = { label = 'writes code', steps = { { at = 'desk', pose = 'sitting' } } },
    }, activities),
    effects = { fright = { text = { '!' }, colour = '#ffffff' } },
    states = { standing = 'stand', working = 'work', idle = 'rest' },
  })
  size = size or { WIDTH, HEIGHT }
  return scene.stage_of(pack, size[1], size[2], { random = random or scene.always(0) })
end

--- The cells the characters drawn in `colours` are at, at each of `times`,
--- and the picture at each; the stage is advanced every twentieth of a second
--- up to the last.
---
---@param stage aineo.office_scene.Stage
---@param agents fun(time: number): aineo.office_states.Agent[] the agents at a time
---@param times number[] in increasing order
---@param colours string[] `#rrggbb`
---@param asked? fun(time: number): table<string, string> what each kind of animal is asked to play at a time; nothing when not given
---@return table<number, string[]> cells by time, in the order of `colours`
---@return table<number, aineo.office_scene.Picture> pictures by time
local function cells_at(stage, agents, times, colours, asked)
  local seen, pictures = {}, {}
  local tick = 0
  for _, time in ipairs(times) do
    while tick / 20 <= time do
      stage.advance(agents(tick / 20), tick / 20, asked and asked(tick / 20))
      tick = tick + 1
    end
    pictures[time] = stage.picture()
    seen[time] = vim.tbl_map(function(colour)
      return scene.agent_cell(pictures[time], WIDTH, HEIGHT, colour)
    end, colours)
  end
  return seen, pictures
end

--- Advances `stage` every twentieth of a second from 0 to `seconds`.
---
---@param stage aineo.office_scene.Stage
---@param agents fun(time: number): aineo.office_states.Agent[] the agents at a time
---@param seconds number
local function advance_until(stage, agents, seconds)
  for tick = 0, seconds * 20 do
    stage.advance(agents(tick / 20), tick / 20)
  end
end

--- No agent.
---
---@return aineo.office_states.Agent[]
local function nobody()
  return {}
end

local T = MiniTest.new_set({
  hooks = {
    post_once = scene.cleanup,
  },
})

T['the mouse'] = MiniTest.new_set()

T['the mouse']['comes out of its hole to the crumb, and goes back in'] = function()
  local stage = aisle_stage({ mouse = MOUSE }, { venture = venture_for(2) })

  local seen = cells_at(stage, nobody, { 0.5, 2, 5 }, { BLUE })

  eq({ seen[0.5][1], seen[2][1], seen[5][1] }, { '0,1', '10,1', '0,1' })
end

--- The column of a cell given as `column,row`; none for 'nowhere'.
---
---@param cell string
---@return integer|nil
local function column_of(cell)
  return tonumber(cell:match('^(%d+),'))
end

--- The activities of a cat that chases the mouse back into its hole and then
--- stares at it from beside it for three seconds, and curls up in its basket otherwise;
--- its pose in the basket is `basket_pose`. The mouse goes out to the crumb for
--- twenty seconds.
---
---@param basket_pose string
---@return table activities
local function chase_activities(basket_pose)
  return {
    venture = venture_for(20),
    flee = { steps = { { at = 'hole', runs = true } } },
    chase = {
      steps = {
        { follow = 'the_one_it_chases', runs = true, for_seconds = 30 },
        { at = 'next_to_the_one_it_chases', for_seconds = 3 },
      },
    },
    curl_up = {
      who = 'cat',
      during = { 'always' },
      steps = { { at = 'basket', pose = basket_pose } },
    },
  }
end

--- The cat that chases the mouse within ten cells, in `CAT`'s looks.
local CHASING_CAT = vim.tbl_extend('force', CAT, {
  chases = { mouse = { within = 10, play = 'chase', the_one_chased_plays = 'flee' } },
})

T['the cat'] = MiniTest.new_set()

T['the cat']['chases the mouse back into its hole, stares at the hole, and goes back to its life'] = function()
  local stage = aisle_stage({ mouse = MOUSE, cat = CHASING_CAT }, chase_activities('standing'))

  local seen = cells_at(stage, nobody, { 1, 2, 4, 9 }, { GREEN, BLUE })

  eq({
    seen[1],
    column_of(seen[2][1]) < 20,
    column_of(seen[2][2]) < 10,
    seen[4],
    seen[9],
  }, { { '20,1', '0,1' }, true, true, { '1,1', '0,1' }, { '20,1', '0,1' } })
end

--- The mouse's life when it never comes out: it stays in its hole.
local STAY_IN = { who = 'mouse', during = { 'always' }, steps = { { at = 'hole' } } }

T['the mouse']['comes out when the office asks it to, though its own life keeps it in'] = function()
  local outing = venture_for(2)
  outing.during = nil
  local stage = aisle_stage({ mouse = MOUSE }, { stay_in = STAY_IN, outing = outing })
  local asked_for_an_outing = function(time)
    return time < 3 and { mouse = 'outing' } or nil
  end

  local seen = cells_at(stage, nobody, { 0.5, 2, 8 }, { BLUE }, asked_for_an_outing)

  eq({ seen[0.5][1], seen[2][1], seen[8][1] }, { '0,1', '10,1', '0,1' })
end

T['the cat']['does not chase the mouse while it is in its hole, however near'] = function()
  local cat = vim.tbl_extend('force', CAT, {
    chases = { mouse = { within = 30, play = 'chase', the_one_chased_plays = 'flee' } },
  })
  local activities = chase_activities('standing')
  activities.venture = STAY_IN
  local stage = aisle_stage({ mouse = MOUSE, cat = cat }, activities)

  local seen = cells_at(stage, nobody, { 6 }, { GREEN, BLUE })

  eq(seen[6], { '20,1', '0,1' })
end

T['the cat']['asked to chase, runs after the mouse out on the floor, and sends it home once near'] = function()
  local cat = vim.tbl_extend('force', CAT, {
    chases = { mouse = { within = 3, play = 'chase', the_one_chased_plays = 'flee' } },
  })
  local stage = aisle_stage({ mouse = MOUSE, cat = cat }, chase_activities('standing'))
  local asked_to_chase = function(time)
    return time >= 3 and { cat = 'chase' } or nil
  end

  local seen = cells_at(stage, nobody, { 2.9, 3.3, 8 }, { GREEN, BLUE }, asked_to_chase)

  eq({ seen[2.9], column_of(seen[3.3][1]) < 20, seen[8][2] }, { { '20,1', '10,1' }, true, '0,1' })
end

T['the cat']['does not chase the mouse while it sleeps'] = function()
  local stage = aisle_stage({ mouse = MOUSE, cat = CHASING_CAT }, chase_activities('napping'))

  local seen = cells_at(stage, nobody, { 4 }, { GREEN, BLUE })

  eq(seen[4], { '20,1', '10,1' })
end

--- The agent that is scared of the mouse within four cells, in `AGENT`'s
--- looks.
local SCARED_AGENT = vim.tbl_extend('force', AGENT, {
  scared_of = { mouse = { within = 4, play = 'take_fright' } },
})

--- The activities of an agent that takes fright: it starts for half a second,
--- showing its fright, and runs away from the mouse; the mouse goes out to
--- the crumb for `seconds`.
---
---@param seconds number
---@return table activities
local function fright_activities(seconds)
  return {
    venture = venture_for(seconds),
    take_fright = {
      label = 'runs from the mouse',
      steps = {
        { pose = 'standing', effect = 'fright', for_seconds = 0.5 },
        { at = 'away_from_what_scared_it', runs = true },
      },
    },
  }
end

--- What the picture's row `row`, from 0, shows at `column`, from 0, as
--- `scene.sketch()` draws it: `t` for text.
---
---@param picture aineo.office_scene.Picture
---@param row integer
---@param column integer
---@return string
local function drawn_at(picture, row, column)
  return scene.sketch(picture, WIDTH, {})[row + 1]:sub(column + 1, column + 1)
end

T['an agent'] = MiniTest.new_set()

T['an agent']['at work runs from the mouse that comes near, showing its fright'] = function()
  local stage = aisle_stage({ mouse = MOUSE, agent = SCARED_AGENT }, fright_activities(20))
  local working = function()
    return scene.agents_in('working')
  end

  local seen, pictures = cells_at(stage, working, { 1, 1.9, 4 }, { scene.AGENT })

  eq({
    seen[1][1],
    seen[1.9][1],
    drawn_at(pictures[1.9], 0, 12),
    column_of(seen[4][1]) > 14,
  }, { '12,1', '12,1', 't', true })
end

--- The line of the status list about the first agent, in a picture of a
--- stage 24 rows tall: the second of its lines, after the rule.
---
---@param picture aineo.office_scene.Picture
---@return string
local function first_agents_status(picture)
  return vim.trim((picture.rows[21].text:gsub('▀', ' '):gsub('▄', ' ')))
end

T['an agent']['is said to do what its state asks for while it runs from the mouse'] = function()
  local stage = aisle_stage(
    { mouse = MOUSE, agent = SCARED_AGENT },
    fright_activities(20),
    { 40, 24 }
  )
  local working = function()
    return scene.agents_in('working')
  end

  local _, pictures = cells_at(stage, working, { 3 }, {})

  eq(first_agents_status(pictures[3]), '● main      writes code')
end

T['an agent']['goes back to its desk once the mouse is back in its hole'] = function()
  local stage = aisle_stage({ mouse = MOUSE, agent = SCARED_AGENT }, fright_activities(2))
  local working = function()
    return scene.agents_in('working')
  end

  local seen = cells_at(stage, working, { 3, 7 }, { scene.AGENT, BLUE })

  eq({ column_of(seen[3][1]) > 14, seen[7] }, { true, { '12,1', '0,1' } })
end

T['an agent']['goes back, once the mouse is home, to what the state it is in by then asks for'] = function()
  local stage = aisle_stage({ mouse = MOUSE, agent = SCARED_AGENT }, fright_activities(2))
  local working_then_standing = function(time)
    return scene.agents_in(time < 3 and 'working' or 'standing')
  end

  local seen = cells_at(stage, working_then_standing, { 2.9, 3.5, 8 }, { scene.AGENT })

  eq({ seen[3.5][1] == seen[2.9][1], seen[8][1] }, { true, '14,1' })
end

T['an agent']['goes back once the cat has chased the mouse into its hole'] = function()
  local activities = vim.tbl_extend('force', chase_activities('standing'), fright_activities(20))
  local stage = aisle_stage({ mouse = MOUSE, cat = CHASING_CAT, agent = SCARED_AGENT }, activities)
  local working = function()
    return scene.agents_in('working')
  end

  local seen = cells_at(stage, working, { 6 }, { scene.AGENT, BLUE })

  eq(seen[6], { '12,1', '0,1' })
end

T['an agent']['goes back to what it picked to do while idle, once the mouse is home'] = function()
  local activities = vim.tbl_extend('force', fright_activities(2), {
    rest = { steps = { { at = 'aside', for_seconds = 0.2 } } },
    nap = { during = { 'idle' }, steps = { { at = 'desk', pose = 'sitting' } } },
    read = { during = { 'idle' }, steps = { { at = 'basket' } } },
  })
  local stage = aisle_stage(
    { mouse = MOUSE, agent = SCARED_AGENT },
    activities,
    nil,
    scene.sequence({ 0, 0 }, 0.99)
  )
  local idle = function()
    return scene.agents_in('idle')
  end

  local seen = cells_at(stage, idle, { 1, 8 }, { scene.AGENT })

  eq({ seen[1][1], seen[8][1] }, { '12,1', '12,1' })
end

--- The pictures of `stage` every tenth of a second over `seconds`, with
--- `agents` in the office.
---
---@param stage aineo.office_scene.Stage
---@param agents aineo.office_states.Agent[]
---@param seconds number
---@return aineo.office_scene.Picture[]
local function pictures_over(stage, agents, seconds)
  local pictures = {}
  for tick = 0, seconds * 10 do
    stage.advance(agents, tick / 10)
    pictures[#pictures + 1] = stage.picture()
  end
  return pictures
end

T['an office without a mouse'] = MiniTest.new_set()

T['an office without a mouse']['plays the same whether its characters chase mice and fear them or not'] = function()
  local activities = vim.tbl_extend('force', chase_activities('standing'), fright_activities(20), {
    wander = { who = 'cat', during = { 'always' }, steps = { { at = 'crumb', for_seconds = 1 } } },
  })
  local reacting = aisle_stage({ cat = CHASING_CAT, agent = SCARED_AGENT }, activities)
  local plain = aisle_stage({ cat = CAT, agent = AGENT }, activities)
  local crew = scene.agents_in('working', 'standing')

  eq(pictures_over(reacting, crew, 8), pictures_over(plain, crew, 8))
end

T['the cat']['runs after the mouse it chases, not after an agent walking nearer to it'] = function()
  local width = 31
  local pack = scene.people_pack('# plan\n \n h.........c..ak...............f\n', {
    h = { spot = 'hole' },
    c = { spot = 'crumb' },
    a = { spot = 'aside' },
    k = { spot = 'basket' },
    f = { spot = 'far' },
  }, {
    characters = {
      agent = AGENT,
      mouse = MOUSE,
      cat = vim.tbl_extend('force', CAT, {
        chases = { mouse = { within = 5, play = 'chase', the_one_chased_plays = 'flee' } },
      }),
    },
    activities = vim.tbl_extend('force', chase_activities('standing'), {
      stand = { steps = { { at = 'aside' } } },
      work = { steps = { { at = 'far' } } },
    }),
    states = { standing = 'stand', working = 'work' },
  })
  local stage = scene.stage_of(pack, width, 1, { random = scene.always(0) })
  local walking_away_at_1_6 = function(time)
    return scene.agents_in(time < 1.6 and 'standing' or 'working')
  end

  advance_until(stage, walking_away_at_1_6, 2)

  eq(column_of(scene.agent_cell(stage.picture(), width, 1, GREEN)) < 14, true)
end

T['a step that runs'] = MiniTest.new_set()

T['a step that runs']['takes its character to its spot twice as fast as a walk'] = function()
  local stage = aisle_stage({}, {
    stand = { steps = { { at = 'away' } } },
    work = { steps = { { at = 'basket', runs = true } } },
  })

  local seen = cells_at(stage, function(time)
    return scene.agents_in(time < 1 and 'standing' or 'working')
  end, { 1.8 }, { scene.AGENT })

  eq(seen[1.8][1], '20,1')
end

return T
