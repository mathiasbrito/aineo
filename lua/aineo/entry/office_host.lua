--- The host aineo hands the office, in the composition root: everything the
--- office takes from aineo, behind one versioned table
--- (`aineo.entry.OfficeHost`), so that the office, a plugin of its own,
--- requires no home of aineo's. The office is handed it when it is made and
--- whenever it is asked something.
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

---@class aineo.entry.OfficeHost
---@field api_version integer the version of the office API the host speaks
---@field cover aineo.entry.OfficeHostCover the floating window over an area of the screen the office draws in (`aineo.cover`)
---@field follow_transcript fun(options: aineo.transcript.FollowOptions): aineo.transcript.Follower follows a session's transcript, and those of its subagents, as Claude Code writes them, telling each signal
---@field lua_pattern_problem fun(pattern: string): string|nil what is wrong with a Lua pattern a user or a pack writes to match a command: Lua cannot read it whole, or it repeats more than once; `nil` when nothing is
---@field clock fun(): number the time in seconds, from any origin, that only grows
---@field random fun(count: integer): integer a whole number from 1 to `count`, picked at random
---@field report_tool fun(): string the name of aineo's report tool, as Claude Code calls it

---@class aineo.entry.OfficeHostCover
---@field open fun(area: aineo.layout.Area, options: aineo.cover.Options): aineo.cover.Cover opens a window over exactly the cells of `area`
---@field close fun(cover: aineo.cover.Cover) closes the window, if it is open, and wipes its buffer
---@field place fun(cover: aineo.cover.Cover, area: aineo.layout.Area) moves the window over exactly the cells of `area`
---@field covers fun(cover: aineo.cover.Cover, window: integer): boolean whether `window` is the cover's own
---@field window_under fun(cover: aineo.cover.Cover, area: aineo.layout.Area): integer|nil a window of `area` beneath the cover
---@field area_holds fun(area: aineo.layout.Area, window: integer): boolean whether `window` lies in the cells of `area`

--- The host aineo hands the office.
---
---@return aineo.entry.OfficeHost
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
