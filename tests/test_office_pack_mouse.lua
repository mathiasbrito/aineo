local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local fixture = dofile('tests/helpers/fixture.lua')
local files = dofile('tests/helpers/office_pack_files.lua')
local office_pack = require('aineo.office_pack')
local office_host = dofile('tests/helpers/office_host.lua')

--- The states the tests' packs are checked against.
local STATE_NAMES = { 'standing', 'working', 'resting', 'idle' }

local POSES = {
  standing = { art = { 'person' } },
  walking = { art = { 'person' } },
  sitting = { art = { 'person' }, sitting = true },
  typing = { like = 'sitting', effect = 'busy_dots' },
}

--- The directory the packs of the cases are written in.
---
---@return string
local function pack_root()
  return fixture.directory('office_pack_mouse')
end

--- The smallest pack's agent, and the characters of `more`.
---
---@param more table
---@return table characters
local function characters_with(more)
  return vim.tbl_extend(
    'force',
    { agent = { colours = { '#a6e3a1' }, poses = vim.deepcopy(POSES) } },
    more
  )
end

--- The smallest pack with `changes` to its fields, written under the
--- directory `case` of the cases' own.
---
---@param case string
---@param changes table
---@return string folder
---@return string text of pack.lua
local function written_pack(case, changes)
  local text = files.pack_text(changes)
  return files.write_pack(vim.fs.joinpath(pack_root(), case), 'small', { ['pack.lua'] = text }),
    text
end

--- The smallest pack with `changes` to its fields, loaded.
---
---@param case string
---@param changes table
---@return aineo.office_pack.Pack|nil
local function loaded_pack(case, changes)
  local folder = written_pack(case, changes)
  return office_pack.load({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'small',
    folders = { folder },
    state_names = STATE_NAMES,
  })
end

--- The problems of the smallest pack with `changes`, each as `{ line,
--- message }`, and the text of its pack.lua.
---
---@param case string
---@param changes table
---@return table[] problems
---@return string text
local function pack_problems(case, changes)
  local folder, text = written_pack(case, changes)
  local told = {}
  for _, problem in
    ipairs(office_pack.check({
      lua_pattern_problem = office_host.host().lua_pattern_problem,
      name = 'small',
      folders = { folder },
      state_names = STATE_NAMES,
    }))
  do
    table.insert(told, { problem.line, problem.message })
  end
  return told, text
end

local T = MiniTest.new_set({
  hooks = {
    post_once = function()
      vim.fn.delete(pack_root(), 'rf')
    end,
  },
})

T['pack.lua'] = MiniTest.new_set()

T['pack.lua']['gives a mouse only to a pack that draws one, one by default, living in its home'] = function()
  local without = loaded_pack('no_mouse', {})
  local with = loaded_pack('mouse', {
    characters = characters_with({ mouse = { poses = vim.deepcopy(POSES), lives_in = 'desk' } }),
  })

  eq({ without.mouse, with.mouse.how_many, with.mouse.lives_in }, { nil, 1, 'desk' })
end

T['pack.lua']['gives a character what it chases and what scares it, the subagent the agent’s'] = function()
  local pack = loaded_pack('reactions', {
    characters = characters_with({
      agent = {
        colours = { '#a6e3a1' },
        poses = vim.deepcopy(POSES),
        scared_of = { mouse = { within = 6, play = 'stand' } },
      },
      cat = {
        poses = vim.deepcopy(POSES),
        chases = { mouse = { within = 9, play = 'work', the_one_chased_plays = 'stand' } },
      },
    }),
  })

  eq({ pack.subagent.scared_of, pack.cat.chases }, {
    { mouse = { within = 6, play = 'stand' } },
    { mouse = { within = 9, play = 'work', the_one_chased_plays = 'stand' } },
  })
end

--- Packs with something wrong in one of the fields of the mouse, the chase
--- and the scare: the fields to change, the field the problem is on, and what
--- it says.
local WRONG_FIELDS = {
  {
    'a scare within no cell',
    {
      characters = characters_with({
        subagent = { scared_of = { mouse = { within = 0, play = 'stand' } } },
      }),
    },
    'characters',
    'characters.subagent.scared_of.mouse.within must be a whole number of at least 1',
  },
  {
    'a chase that plays an activity the pack lacks',
    {
      characters = characters_with({
        cat = {
          poses = vim.deepcopy(POSES),
          chases = { mouse = { within = 4, play = 'pounce' } },
        },
      }),
    },
    'characters',
    'characters.cat.chases.mouse.play names the activity “pounce”, which the pack does not have',
  },
  {
    'a chase of a kind no pack draws',
    {
      characters = characters_with({
        cat = { poses = vim.deepcopy(POSES), chases = { bird = { within = 4, play = 'stand' } } },
      }),
    },
    'characters',
    'characters.cat.chases.bird must be one of agent, subagent, cat, mouse',
  },
  {
    'a home that is not a name',
    {
      characters = characters_with({ mouse = { poses = vim.deepcopy(POSES), lives_in = 'A hole' } }),
    },
    'characters',
    'characters.mouse.lives_in must be a name of lowercase words joined by _',
  },
  {
    'a pose asleep that is not true or false',
    {
      characters = characters_with({
        cat = {
          poses = vim.tbl_extend('force', vim.deepcopy(POSES), {
            napping = { art = { 'person' }, asleep = 'yes' },
          }),
        },
      }),
    },
    'characters',
    'characters.cat.poses.napping.asleep must be true or false',
  },
  {
    'a step that runs by a number',
    {
      activities = {
        stand = { steps = { { at = 'desk', pose = 'standing', runs = 2 } } },
        work = { steps = { { at = 'desk', pose = 'typing' } } },
      },
    },
    'activities',
    'activities.stand.steps[1].runs must be true or false',
  },
  {
    'an activity of a kind no pack draws',
    {
      activities = {
        stand = { steps = { { at = 'desk', pose = 'standing' } } },
        work = { steps = { { at = 'desk', pose = 'typing' } } },
        sing = { who = 'bird', during = { 'always' }, steps = { { at = 'desk' } } },
      },
    },
    'activities',
    'activities.sing.who must be one of agents, cat, mouse',
  },
}

T['pack.lua']['with something wrong in a field of the mouse is told with the line of the field'] =
  MiniTest.new_set({
    parametrize = vim.tbl_map(function(case)
      return { case[1], case[2], case[3], case[4] }
    end, WRONG_FIELDS),
  })

T['pack.lua']['with something wrong in a field of the mouse is told with the line of the field']['case'] = function(
  name,
  changes,
  key,
  message
)
  local told, text = pack_problems(name:gsub('%W', '_'), changes)

  eq(told, { { files.line_of(text, key), message } })
end

--- The fields of a pack that draws a mouse living in the spot `hole`, with
--- an activity of its own there.
local MOUSE_IN_A_HOLE = {
  characters = characters_with({ mouse = { poses = vim.deepcopy(POSES), lives_in = 'hole' } }),
  activities = {
    stand = { steps = { { at = 'desk', pose = 'standing' } } },
    work = { steps = { { at = 'desk', pose = 'typing' } } },
    hide = { who = 'mouse', during = { 'always' }, steps = { { at = 'hole' } } },
  },
}

T['pack.lua']['draws no mouse whose home its floor lacks, and says so'] = function()
  local folder, text = written_pack('homeless', MOUSE_IN_A_HOLE)

  local pack = office_pack.load({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'small',
    folders = { folder },
    state_names = STATE_NAMES,
  })
  local told = office_pack.check({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'small',
    folders = { folder },
    state_names = STATE_NAMES,
  })

  eq({ pack.mouse, told[1].line, told[1].message, #told }, {
    nil,
    files.line_of(text, 'characters'),
    'characters.mouse lives in the spot “hole”, which the floor does not have: the pack draws no mouse',
    1,
  })
end

T['pack.lua']['draws, with no word said, no mouse it is given by the pack it is based on when its own floor lacks the home'] = function()
  local root = vim.fs.joinpath(pack_root(), 'inherited')
  local with_a_hole = vim.tbl_extend('force', MOUSE_IN_A_HOLE, {
    floor = {
      plan = 'floor.txt',
      floor_colour = 'floor',
      wall_colour = 'wall',
      legend = {
        D = { piece = 'person' },
        s = { spot = 'desk', sitting = true },
        h = { spot = 'hole' },
      },
    },
  })
  files.write_pack(root, 'small', {
    ['pack.lua'] = files.pack_text(with_a_hole),
    ['floor.txt'] = files.PLAN_TEXT:gsub('D%.%.#', 'Dh.#'),
  })
  local folder = files.write_pack(root, 'other', {
    ['pack.lua'] = files.description_text({
      format = 1,
      name = 'other',
      based_on = 'small',
      floor = {
        plan = 'floor.txt',
        floor_colour = 'floor',
        wall_colour = 'wall',
        legend = { D = { piece = 'person' }, s = { spot = 'desk', sitting = true } },
      },
    }),
  })

  local base = office_pack.load({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'small',
    folders = { folder },
    state_names = STATE_NAMES,
  })
  local pack = office_pack.load({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'other',
    folders = { folder },
    state_names = STATE_NAMES,
  })
  local told = office_pack.check({
    lua_pattern_problem = office_host.host().lua_pattern_problem,
    name = 'other',
    folders = { folder },
    state_names = STATE_NAMES,
  })

  eq({ base.mouse ~= nil, pack.mouse, told }, { true, nil, {} })
end

T['pack.lua']['accepts a step that runs after the one its character chases'] = function()
  local told = pack_problems('runs_after', {
    characters = characters_with({
      cat = {
        poses = vim.tbl_extend(
          'force',
          vim.deepcopy(POSES),
          { napping = { art = { 'person' }, asleep = true } }
        ),
        chases = { mouse = { within = 4, play = 'pounce', the_one_chased_plays = 'stand' } },
      },
      mouse = { poses = vim.deepcopy(POSES), lives_in = 'desk' },
    }),
    activities = {
      stand = { steps = { { at = 'desk', pose = 'standing' } } },
      work = { steps = { { at = 'desk', pose = 'typing' } } },
      pounce = { steps = { { follow = 'the_one_it_chases', runs = true, for_seconds = 3 } } },
      hide = { who = 'mouse', during = { 'always' }, steps = { { at = 'desk', runs = true } } },
    },
  })

  eq(told, {})
end

T['pack.lua']['knows the spot a character that takes fright runs to'] = function()
  local told = pack_problems('flee', {
    activities = {
      stand = { steps = { { at = 'desk', pose = 'standing' } } },
      work = { steps = { { at = 'desk', pose = 'typing' } } },
      take_fright = { steps = { { at = 'away_from_what_scared_it', runs = true } } },
    },
  })

  eq(told, {})
end

return T
