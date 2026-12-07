--- A stand-in for the office's entry module, `require('aineo_office')`, for
--- aineo's suites, which run without the plugin aineo-office: it speaks
--- version 1 of the office API, keeps in `told` what aineo hands it and asks
--- of it, and answers from `answers`, which a test sets before it asks
--- (`tests/helpers/office_stub.lua` puts it on 'runtimepath').
---
--- What it answers, unless `answers` says otherwise: the packs `default` and
--- `stand_in`, each with no problem and each usable, two lines of states, a
--- new pack made in `<into>/<name>`, and an office that follows no session
--- (`followed_sessions`).

local M = {}

M.api_version = 1

--- Marks this module as the stand-in, for a test that asks which entry
--- module aineo found.
M.is_stand_in = true

--- What a test sets for the stand-in to answer, over `DEFAULT_ANSWERS`.
M.answers = {}

--- What the stand-in has been handed and asked.
M.told = {
  made = 0,
  host_versions = {},
  waits = {},
  reports = {},
  let_go = 0,
  session_changed = 0,
  session_ended = 0,
  session_started = 0,
  shown = 0,
  reset = 0,
  reloaded = 0,
  previewed = {},
  checked = {},
  loaded = {},
  started = {},
  health = {},
}

--- The tab handed to the last office the stand-in made; none before.
---@type table|nil
M.last_tab = nil

--- What the stand-in answers when a test sets nothing.
local DEFAULT_ANSWERS = {
  pack_names = { 'default', 'stand_in' },
  problems = {},
  usable_packs = { 'default', 'stand_in' },
  state_lines = { 'state one', 'state two' },
  followed_sessions = {},
}

--- What the stand-in answers: `M.answers` over `DEFAULT_ANSWERS`.
---
---@return table
local function answers()
  return vim.tbl_extend('force', DEFAULT_ANSWERS, M.answers)
end

--- Counts one call of the office's operation `name` in `M.told`.
---
---@param name string
---@return fun()
local function counting(name)
  return function()
    M.told[name] = M.told[name] + 1
  end
end

--- Makes a tab's office, which keeps what it is told; the first office made
--- reads the settings the tab hands it, and `M.last_tab` holds the tab.
---
---@param host table
---@param tab table
---@return table
function M.new_office(host, tab)
  M.told.made = M.told.made + 1
  table.insert(M.told.host_versions, host.api_version)
  M.told.settings = M.told.settings or tab.settings()
  M.last_tab = tab
  return {
    permission_wait = function(agent)
      table.insert(M.told.waits, agent)
    end,
    report_arrived = function(report)
      table.insert(M.told.reports, report)
    end,
    session_changed = counting('session_changed'),
    session_ended = counting('session_ended'),
    session_started = counting('session_started'),
    follows_session = function(session)
      return vim.list_contains(answers().followed_sessions, session)
    end,
    show_now = counting('shown'),
    reset = counting('reset'),
    reload = counting('reloaded'),
    preview = function(name)
      table.insert(M.told.previewed, name or vim.NIL)
    end,
    let_go = counting('let_go'),
  }
end

--- The names of the packs `answers.pack_names` gives.
---
---@return string[]
function M.pack_names()
  return answers().pack_names
end

--- The problems `answers.problems` gives, for any pack; the choice is kept.
---
---@param _ table the host
---@param choice table
---@return table[]
function M.check_pack(_, choice)
  table.insert(M.told.checked, choice)
  return answers().problems
end

--- The pack `choice.name` when `answers.usable_packs` lists it, else none,
--- with a problem that says so; the choice is kept.
---
---@param _ table the host
---@param choice table
---@return table|nil pack
---@return table[] problems
function M.load_pack(_, choice)
  table.insert(M.told.loaded, choice)
  if vim.list_contains(answers().usable_packs, choice.name) then
    return { name = choice.name }, {}
  end
  return nil, { { message = ('the stand-in cannot use “%s”'):format(choice.name) } }
end

--- The lines `answers.state_lines` gives, after the pack's name.
---
---@param pack table
---@return string[]
function M.describe_states(pack)
  return vim.list_extend({ 'pack ' .. pack.name }, answers().state_lines)
end

--- Each problem as an item of the quickfix list, its message as the text.
---
---@param problems table[]
---@return table[]
function M.quickfix_items(problems)
  return vim.tbl_map(function(problem)
    return { filename = problem.file, lnum = problem.line, text = problem.message }
  end, problems)
end

--- The folder `into`/`name`, made nowhere, or `answers.start_refusal` when it
--- is set; the request is kept.
---
---@param name string
---@param into string
---@return string|nil directory
---@return string|nil refusal
function M.start_pack(name, into)
  table.insert(M.told.started, { name = name, into = into })
  local refusal = answers().start_refusal
  if refusal then
    return nil, refusal
  end
  return vim.fs.joinpath(into, name), nil
end

--- The office's settings: `office.idle_ms`, `office.pack`, `office.pieces`
--- and `office.commands`, with defaults and plain checks of their types; the
--- Lua patterns of `office.commands` are checked by the host's
--- `lua_pattern_problem()`.
---
---@param host table
---@return table[]
function M.settings(host)
  return {
    {
      name = 'office.idle_ms',
      default = 180000,
      validator = function(value)
        return value == false or (type(value) == 'number' and value >= 1)
      end,
      expected = 'a whole number of at least 1, or false',
    },
    {
      name = 'office.pack',
      default = 'default',
      validator = function(value)
        return type(value) == 'string' or vim.islist(value)
      end,
      expected = 'a name, or a list of names',
    },
    {
      name = 'office.pieces',
      default = {},
      validator = function(value)
        return type(value) == 'table'
      end,
      expected = 'a table of piece names and art files',
    },
    {
      name = 'office.commands',
      default = { tests = { 'make test' } },
      validator = function(value)
        if type(value) ~= 'table' then
          return false
        end
        for _, matches in pairs(value) do
          for _, match in ipairs(type(matches) == 'table' and matches or {}) do
            local problem = type(match) == 'table' and host.lua_pattern_problem(match.lua_pattern)
            if problem then
              return false, ("the Lua pattern '%s': %s"):format(match.lua_pattern, problem)
            end
          end
        end
        return true
      end,
      expected = 'a table of lists of matches',
    },
  }
end

--- Reports, under the heading `Office`, the pack of the settings it is
--- handed, and keeps them (`vim.NIL` for none).
---
---@param _ table the host
---@param settings table|nil
function M.check_health(_, settings)
  table.insert(M.told.health, settings or vim.NIL)
  vim.health.start('Office')
  vim.health.ok(
    ('the stand-in office is handed office.pack %s'):format(vim.inspect(settings and settings.pack))
  )
end

return M
