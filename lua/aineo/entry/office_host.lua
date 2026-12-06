--- The host aineo hands the office, in the composition root: everything the
--- office takes from aineo, behind one versioned table (the office entry
--- module's `aineo.office_plugin.Host`), so that the office requires no home
--- of aineo's. The office is handed it when it is made and whenever it is
--- asked something.
---
--- Making the host loads no home but the configuration: the cover, the
--- transcript follower and the report tool's home are required the first time
--- the office calls them.

local M = {}

--- The version of the office API this aineo speaks: the shape of the host it
--- hands, and the shape of the office entry module it takes
--- (`aineo.entry.office_locator`).
M.API_VERSION = 1

--- The cover's operation `name` (`aineo.cover`), the home required when the
--- office first calls it.
---
---@param name string
---@return function
local function cover_operation(name)
  return function(...)
    return require('aineo.cover')[name](...)
  end
end

--- A whole number from 1 to `count`, picked at random.
---
---@param count integer
---@return integer
local function random_pick(count)
  return math.random(count)
end

--- The host aineo hands the office.
---
---@return aineo.office_plugin.Host
function M.host()
  return {
    api_version = M.API_VERSION,
    cover = {
      open = cover_operation('open'),
      close = cover_operation('close'),
      place = cover_operation('place'),
      covers = cover_operation('covers'),
      window_under = cover_operation('window_under'),
      area_holds = cover_operation('area_holds'),
    },
    follow_transcript = function(options)
      return require('aineo.transcript').follow(options)
    end,
    lua_pattern_problem = require('aineo.config').lua_pattern_problem,
    clock = function()
      return vim.uv.hrtime() / 1e9
    end,
    random = random_pick,
    report_tool = function()
      return require('aineo.mcp').report_tool_name()
    end,
  }
end

return M
