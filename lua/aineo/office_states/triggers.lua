--- A pack's custom triggers: a match on a tool call that names the activity an
--- agent plays while the call runs, in place of the activity its state gives.
--- Pure; a trigger costs a string match on a signal already read.

local matching = require('aineo.office_states.matching')

local M = {}

--- The kind of agent that makes a call, for a trigger's `agent` field.
---@alias aineo.office_states.AgentKind 'main'|'subagent'

--- One trigger of a pack.
---@class aineo.office_states.Trigger
---@field when table<string, aineo.office_states.Rule> the call it matches: `tool`, `agent`, and any field of the tool's input by its own name; every field must match
---@field play string the activity played while the call runs

--- The value of the field `name` of the call `signal` carries: its tool, the
--- kind of agent that makes it, or a field of the tool's input.
---
---@param signal aineo.transcript.Signal a `tool_started` signal
---@param agent_kind aineo.office_states.AgentKind
---@param name string
---@return any
local function field_of_call(signal, agent_kind, name)
  if name == 'tool' then
    return signal.tool
  elseif name == 'agent' then
    return agent_kind
  end
  return (signal.input or {})[name]
end

--- Whether the call matches `trigger`: it has a `when` with at least one field
--- and a `play`, and every field of the `when` matches.
---
---@param trigger any
---@param signal aineo.transcript.Signal
---@param agent_kind aineo.office_states.AgentKind
---@param lua_pattern_problem fun(pattern: string): string|nil the check of a rule's Lua pattern (`matching.matches()`)
---@return boolean
local function matches_call(trigger, signal, agent_kind, lua_pattern_problem)
  if
    type(trigger) ~= 'table'
    or type(trigger.when) ~= 'table'
    or type(trigger.play) ~= 'string'
  then
    return false
  end
  if next(trigger.when) == nil then
    return false
  end
  for name, rule in pairs(trigger.when) do
    if not matching.matches(rule, field_of_call(signal, agent_kind, name), lua_pattern_problem) then
      return false
    end
  end
  return true
end

--- How long matching the triggers of one call may take.
---@class aineo.office_states.TriggerBudget
---@field clock fun(): number the time in seconds, on a clock that only grows
---@field seconds number the most the triggers of one call may take
---@field on_late fun() called when the triggers not tried yet are given up

--- The activity the first of `settings.triggers`, in order, that matches the
--- call `signal` starts names; none when none matches, or there are none. With
--- a `settings.trigger_budget`, the triggers not tried when it is spent are
--- given up, and its `on_late()` is called.
---
---@param signal aineo.transcript.Signal a `tool_started` signal
---@param agent_kind aineo.office_states.AgentKind
---@param settings aineo.office_states.Settings the triggers, their budget and the check of their Lua patterns
---@return string|nil activity
function M.activity_of_call(signal, agent_kind, settings)
  local budget = settings.trigger_budget
  local started = budget and budget.clock()
  for _, trigger in ipairs(settings.triggers or {}) do
    if budget and budget.clock() - started > budget.seconds then
      budget.on_late()
      return nil
    end
    if matches_call(trigger, signal, agent_kind, settings.lua_pattern_problem) then
      return trigger.play
    end
  end
  return nil
end

return M
