--- Which desk each agent of the office has. Pure.
---
--- The agents sit at the desks that exist, in the order they arrived: an
--- agent whose desk still exists keeps it, and the others, in that order,
--- take the lowest desk no agent has, as long as one is left. An agent left
--- without a desk has none until one frees up.

local M = {}

--- The desk of each of `agents` that has one, by its id, from 1.
---
---@param agents { id: string, desk?: integer }[] in the order they arrived, each with the desk it had, if any
---@param desks? integer how many desks exist; none when the plan seats no agent apart, and every agent then has a desk
---@return table<string, integer> desks_by_id
function M.seat(agents, desks)
  local seated, taken = {}, {}
  for _, agent in ipairs(agents) do
    if agent.desk and (not desks or agent.desk <= desks) then
      seated[agent.id], taken[agent.desk] = agent.desk, true
    end
  end
  local lowest_free = 1
  for _, agent in ipairs(agents) do
    if not seated[agent.id] then
      while taken[lowest_free] do
        lowest_free = lowest_free + 1
      end
      if desks and lowest_free > desks then
        return seated
      end
      seated[agent.id], taken[lowest_free] = lowest_free, true
    end
  end
  return seated
end

return M
