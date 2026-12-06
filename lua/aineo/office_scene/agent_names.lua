--- The names the office shows its agents by: the main agent by its id, and
--- each subagent by a first name from `first_names.lua`, picked from its id.
--- Pure.

local cell_text = require('aineo.office_scene.cell_text')
local first_names = require('aineo.office_scene.first_names')
local roles = require('aineo.office_scene.roles')

local M = {}

--- What stands between a subagent's first name and its type.
local SEPARATOR = ' · '

--- The size of the hash an id is turned into: 2^32.
local HASH_SIZE = 4294967296

--- A number from `id` that is the same for the same id on every run: the
--- djb2 hash of its bytes.
---
---@param id string
---@return integer
local function hash_of(id)
  local hash = 5381
  for index = 1, #id do
    hash = (hash * 33 + id:byte(index)) % HASH_SIZE
  end
  return hash
end

--- The first name `id` picks: the one in `first_names` its hash points at,
--- or, when another subagent has that one (`taken`), the next one after it no
--- subagent has; the one its hash points at when every name is taken.
---
---@param id string
---@param taken table<string, true>
---@return string
local function free_name_for(id, taken)
  local first = hash_of(id) % #first_names
  for offset = 0, #first_names - 1 do
    local name = first_names[(first + offset) % #first_names + 1]
    if not taken[name] then
      return name
    end
  end
  return first_names[first + 1]
end

--- The first name of each subagent of `agents`, by its id: the one `kept`
--- gave it, otherwise the one its id picks among those no other subagent has
--- (`free_name_for()`), given in the order of `agents`. A subagent keeps its
--- name for as long as it is in `agents`, whoever arrives.
---
---@param agents aineo.office_states.Agent[] in the order they arrived
---@param kept table<string, string> the first names given before, by id
---@return table<string, string> names
function M.names_of(agents, kept)
  local names, taken = {}, {}
  local subagents = vim.tbl_filter(function(agent)
    return roles.kind_of(agent) == 'subagent'
  end, agents)
  for _, agent in ipairs(subagents) do
    if kept[agent.id] then
      names[agent.id], taken[kept[agent.id]] = kept[agent.id], true
    end
  end
  for _, agent in ipairs(subagents) do
    if not names[agent.id] then
      names[agent.id] = free_name_for(agent.id, taken)
      taken[names[agent.id]] = true
    end
  end
  return names
end

--- What `agent` is shown as, cut to `cells`: for a subagent, its first name
--- `name` and its type (`<name> · <type>`), the type cut first, or its first
--- name alone while its type is not known or when not a letter of the type
--- fits; for the main agent, its id.
---
---@param agent aineo.office_states.Agent
---@param name string|nil its first name; none for the main agent
---@param cells integer
---@return string
function M.label_in(agent, name, cells)
  if not name then
    return cell_text.cut_to(agent.id, cells)
  end
  local named_part = name .. SEPARATOR
  if not agent.agent_type or vim.fn.strchars(named_part) >= cells then
    return cell_text.cut_to(name, cells)
  end
  return cell_text.cut_to(named_part .. agent.agent_type, cells)
end

return M
