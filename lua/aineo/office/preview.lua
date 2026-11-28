--- The preview of an office pack: a scripted show of every state of the
--- office's vocabulary in turn, then of each animal of the pack that lives in
--- a spot coming out of it, each scene with a line naming it over the
--- picture, for the author of a pack to see what the pack draws. The agents
--- and the animals are scripted here, not heard from a transcript: the preview
--- reads no file and calls nothing. The vocabulary is required when a preview
--- is made, so that loading this module loads no other home.

local text_module = require('aineo.office.text')

local M = {}

--- How long the preview shows each state when it is not told, in seconds.
M.DEFAULT_SECONDS_PER_STATE = 9

--- The empty cells kept between the line that names the state and the edge
--- of the office.
local MARGIN_CELLS = 1

--- The group of the line that names the state; linked to the group a
--- colorscheme already colours titles with.
local CAPTION_GROUP = 'AineoOfficePreviewCaption'

--- The tasks the main agent has while it plans, which the whiteboard shows.
local PLANNING_TASKS = {
  { subject = 'Read the spec', done = true },
  { subject = 'Write the test', done = true },
  { subject = 'Make it pass', done = false },
  { subject = 'Review', done = false },
}

--- What the agent on the web looks for, shown on its monitor.
local WEB_CLUE = 'neovim.io'

--- How long after the scene begins the test run's verdict shows, and the
--- printer prints, in seconds.
local VERDICT_AFTER_SECONDS = 3
local REPORT_AFTER_SECONDS = 1

--- The other agents some states need to be seen well, by the main agent's
--- state: a subagent arriving as the main agent delegates, subagents at work
--- as it waits for them, and everyone idle for the random life to play.
local COMPANIONS = {
  delegating = { { id = 'explore', state = 'arriving' } },
  waiting_for_subagents = {
    { id = 'explore', state = 'reading' },
    { id = 'general', state = 'searching' },
  },
  idle = { { id = 'explore', state = 'idle' }, { id = 'general', state = 'idle' } },
}

--- The state the agents of an animal's scene are in: at work at their desks.
local AT_WORK = 'writing_code'

--- The other agent of an animal's scene, at the desk after the main agent's.
local DESK_NEIGHBOUR = 'explore'

--- The part of an animal's scene after which the characters that chase it
--- are asked to.
local CHASED_FROM = 1 / 3

---@class aineo.office.PreviewOptions
---@field start number when the preview begins, on the office's clock, in seconds
---@field seconds_per_state? number how long each state shows; `DEFAULT_SECONDS_PER_STATE` when not given
---@field pack? aineo.office_pack.Pack the pack previewed, whose animals have scenes of their own after the states; none, and the states alone are shown

---@class aineo.office.PreviewScene
---@field name string the state, or the kind of the animal, the scene shows
---@field agents fun(since: number): aineo.office_states.Agent[] the agents of the scene, which began at `since`
---@field asked fun(part: number): table<string, string> the activity each kind of animal is asked to play, `part` of the way through the scene

---@class aineo.office.Preview
---@field agents fun(now: number): aineo.office_states.Agent[] the agents of the scene at `now`, the main agent first
---@field asked fun(now: number): table<string, string> the activity each kind of animal is asked to play at `now`, by kind; none in a scene of a state
---@field caption fun(now: number): string the words that name the scene at `now`
---@field overlay fun(picture: aineo.office_scene.Picture, now: number): aineo.office_scene.Picture the picture with the caption drawn over its first row

--- Makes the highlight group of the caption, unless the user or a
--- colorscheme made it. Remade after a colorscheme clears it.
function M.define_group()
  vim.api.nvim_set_hl(0, CAPTION_GROUP, { link = 'Title', default = true })
end

--- The states of the vocabulary that have a number, in order: the 24 states,
--- not the parents.
---
---@return string[]
local function numbered_states()
  local names = {}
  for _, state in ipairs(require('aineo.office_states').vocabulary()) do
    if state.number then
      table.insert(names, state.name)
    end
  end
  return names
end

--- What the main agent knows in the scene of `state`, which began at `since`:
--- the tasks it plans, what it looks up on the web, how its tests ended, when
--- it reported.
---
---@param state string
---@param since number
---@return aineo.office_states.AgentDetails
local function main_details(state, since)
  local details = { tasks = {} }
  if state == 'planning' then
    details.tasks = PLANNING_TASKS
  elseif state == 'on_the_web' then
    details.web_clue = WEB_CLUE
  elseif state == 'running_tests' then
    details.test_verdict = { passed = true, at = since + VERDICT_AFTER_SECONDS }
  elseif state == 'reporting' then
    details.reported_at = since + REPORT_AFTER_SECONDS
  end
  return details
end

--- The agents of the scene of `state`, which began at `since`: the main agent
--- in the state and the companions the state has.
---
---@param state string
---@param since number
---@return aineo.office_states.Agent[]
local function scene_agents(state, since)
  local agents =
    { { id = 'main', state = state, since = since, details = main_details(state, since) } }
  for _, companion in ipairs(COMPANIONS[state] or {}) do
    table.insert(agents, {
      id = companion.id,
      state = companion.state,
      since = since,
      details = { tasks = {} },
    })
  end
  return agents
end

--- The kinds of character `pack` draws whose description has the field
--- `field`, in the order of their names.
---
---@param pack aineo.office_pack.Pack
---@param field string
---@return string[]
local function kinds_with(pack, field)
  local kinds = vim.tbl_filter(function(kind)
    return type(pack[kind]) == 'table' and pack[kind].poses ~= nil and pack[kind][field] ~= nil
  end, vim.tbl_keys(pack))
  table.sort(kinds)
  return kinds
end

--- Asks no animal for anything.
---
---@return table<string, string>
local function nothing_asked()
  return {}
end

--- The scene of the state `state`.
---
---@param state string
---@return aineo.office.PreviewScene
local function state_scene(state)
  return {
    name = state,
    agents = function(since)
      return scene_agents(state, since)
    end,
    asked = nothing_asked,
  }
end

--- The activity of the life of the animal `kind` of `pack` that takes it out
--- of the spot it lives in: the first, by name, with a step to another spot;
--- none for an animal that lives in no spot, or never leaves it.
---
---@param pack aineo.office_pack.Pack
---@param kind string
---@return string|nil
local function outing_of(pack, kind)
  local home = pack[kind] and pack[kind].lives_in
  if not home then
    return nil
  end
  local names = vim.tbl_keys(pack.activities)
  table.sort(names)
  return vim.iter(names):find(function(name)
    local activity = pack.activities[name]
    return activity.who == kind
      and activity.during ~= nil
      and vim.iter(activity.steps):any(function(step)
        return step.at ~= nil and step.at ~= home
      end)
  end)
end

--- The scene of the animal `kind` of `pack` coming out on `outing`: two
--- agents at work at their desks, the animal asked to play its outing from
--- the start, and each kind of character that chases it asked to play its
--- chase from `CHASED_FROM` of the scene on.
---
---@param pack aineo.office_pack.Pack
---@param kind string
---@param outing string
---@return aineo.office.PreviewScene
local function animal_scene(pack, kind, outing)
  local chasers = {}
  for _, chaser in ipairs(kinds_with(pack, 'chases')) do
    local chase = pack[chaser].chases[kind]
    if chase then
      chasers[chaser] = chase.play
    end
  end
  return {
    name = kind,
    agents = function(since)
      return {
        { id = 'main', state = AT_WORK, since = since, details = { tasks = {} } },
        { id = DESK_NEIGHBOUR, state = AT_WORK, since = since, details = { tasks = {} } },
      }
    end,
    asked = function(part)
      local asked = { [kind] = outing }
      if part >= CHASED_FROM then
        asked = vim.tbl_extend('force', chasers, asked)
      end
      return asked
    end,
  }
end

--- The scenes of a preview of `pack`: one for each state of the vocabulary,
--- in its order, then one for each kind of character of the pack that lives
--- in a spot and has an outing (`outing_of()`), in the order of their names.
---
---@param pack? aineo.office_pack.Pack
---@return aineo.office.PreviewScene[]
local function scenes_of(pack)
  local scenes = vim.tbl_map(state_scene, numbered_states())
  for _, kind in ipairs(pack and kinds_with(pack, 'lives_in') or {}) do
    local outing = outing_of(pack, kind)
    if outing then
      table.insert(scenes, animal_scene(pack, kind, outing))
    end
  end
  return scenes
end

--- A preview that shows each state of the vocabulary in turn, from
--- `options.start`, then each animal of the pack coming out of the spot it
--- lives in, and starts over after the last.
---
---@param options aineo.office.PreviewOptions
---@return aineo.office.Preview
function M.new_preview(options)
  local scenes = scenes_of(options.pack)
  local seconds = options.seconds_per_state or M.DEFAULT_SECONDS_PER_STATE

  --- The number of the scene at `now`, from 0 and growing without end, and
  --- the time it began.
  ---
  ---@param now number
  ---@return integer scene
  ---@return number began
  local function scene_at(now)
    local scene = math.floor((now - options.start) / seconds)
    return scene, options.start + scene * seconds
  end

  local preview = {}

  function preview.agents(now)
    local scene, began = scene_at(now)
    return scenes[scene % #scenes + 1].agents(began)
  end

  function preview.asked(now)
    local scene, began = scene_at(now)
    return scenes[scene % #scenes + 1].asked((now - began) / seconds)
  end

  function preview.caption(now)
    local scene = scene_at(now)
    local index = scene % #scenes + 1
    return ('preview %d/%d · %s'):format(index, #scenes, scenes[index].name)
  end

  function preview.overlay(picture, now)
    local width = vim.fn.strdisplaywidth(picture.rows[1].text)
    local caption = text_module.cut_to_cells(preview.caption(now), width - 2 * MARGIN_CELLS)
    local rows = vim.list_slice(picture.rows)
    rows[1] = text_module.put_over(
      rows[1],
      MARGIN_CELLS,
      vim.fn.strdisplaywidth(caption),
      caption,
      CAPTION_GROUP
    )
    return vim.tbl_extend('force', picture, { rows = rows })
  end

  return preview
end

return M
