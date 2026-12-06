--- The office's entry module, `require('aineo.office_plugin')`: the one module
--- of the office aineo requires, and the whole of what aineo asks of it. It
--- makes a tab's office, does what the commands of an office pack's author ask
--- (find, load and check a pack, list what it draws for each state, start a
--- pack of one's own), owns the `office.*` settings' defaults and checks, and
--- reports the office's health.
---
--- The office takes everything it needs of aineo from the host aineo hands
--- it (`aineo.office_plugin.Host`), and requires no module of aineo's. Each
--- function handed a host refuses one of another version of the office API
--- than `api_version`, with an error of one line naming both versions.
---
--- Loading it loads no other module of the office: each is required when a
--- function first needs it.

local M = {}

--- The version of the office API the office speaks: the shape of the host it
--- takes, and of this module.
M.api_version = 1

---@class aineo.office_plugin.Host
---@field api_version integer the version of the office API the host speaks
---@field cover aineo.office_plugin.HostCover the floating window over an area of the screen the office draws in
---@field follow_transcript fun(options: aineo.transcript.FollowOptions): aineo.transcript.Follower follows a session's transcript, and those of its subagents, as Claude Code writes them, telling each signal
---@field lua_pattern_problem fun(pattern: string): string|nil what is wrong with a Lua pattern a user or a pack writes to match a command: Lua cannot read it whole, or it repeats more than once; `nil` when nothing is
---@field clock fun(): number the time in seconds, from any origin, that only grows
---@field random fun(count: integer): integer a whole number from 1 to `count`, picked at random
---@field report_tool fun(): string the name of aineo's report tool, as Claude Code calls it

---@class aineo.office_plugin.HostCover
---@field open fun(area: aineo.layout.Area, options: aineo.cover.Options): aineo.cover.Cover opens a window over exactly the cells of `area`
---@field close fun(cover: aineo.cover.Cover) closes the window, if it is open, and wipes its buffer
---@field place fun(cover: aineo.cover.Cover, area: aineo.layout.Area) moves the window over exactly the cells of `area`
---@field covers fun(cover: aineo.cover.Cover, window: integer): boolean whether `window` is the cover's own
---@field window_under fun(cover: aineo.cover.Cover, area: aineo.layout.Area): integer|nil a window of `area` beneath the cover
---@field area_holds fun(area: aineo.layout.Area, window: integer): boolean whether `window` lies in the cells of `area`

---@class aineo.office_plugin.Tab
---@field right_side fun(): aineo.layout.Area|nil the screen cells the layout's panes column takes now, nil when it shows none
---@field settings fun(): aineo.office.Settings what the user set for the office, asked each time it shows
---@field transcript fun(): string|nil, number|nil the path of the transcript of the session the office acts out, and when the tab began following that session, in seconds since 1970

--- Raises the error of one line that refuses `host` when it speaks another
--- version of the office API than the office does.
---
---@param host aineo.office_plugin.Host
local function refuse_another_version(host)
  if host.api_version ~= M.api_version then
    error(
      ('aineo-office: aineo hands it version %s of the office API, and it speaks version %d: update the one that is older: :help aineo-office'):format(
        tostring(host.api_version),
        M.api_version
      ),
      0
    )
  end
end

--- The folders packs are in: the `aineo-office` folders of 'runtimepath'.
---
---@return string[]
local function pack_folders()
  return vim.api.nvim_get_runtime_file('aineo-office', true)
end

--- Makes the office of one tab, which counts the user's idleness from then on
--- (`aineo.office`'s `new_office()`), from what `host` and `tab` hand it.
---
---@param host aineo.office_plugin.Host
---@param tab aineo.office_plugin.Tab
---@return aineo.office.Office
function M.new_office(host, tab)
  refuse_another_version(host)
  return require('aineo.office').new_office({
    host = host,
    right_side = tab.right_side,
    pack_folders = pack_folders,
    clock = host.clock,
    settings = tab.settings,
    transcript = tab.transcript,
    random = host.random,
    report_tool = host.report_tool(),
  })
end

---@class aineo.office_plugin.PackChoice
---@field name string the pack's name, the name of its folder
---@field replaced_pieces? table<string, string> art files of the user's own, by the name of the piece each replaces (`office.pieces`)

--- The names of the packs found on the folders packs are in, the
--- `aineo-office` folders of 'runtimepath'.
---
---@return string[]
function M.pack_names()
  return vim.tbl_map(function(found)
    return found.name
  end, require('aineo.office_pack').find(pack_folders()))
end

--- Every problem of the pack `choice.name` alone, whether or not it can be
--- used (`aineo.office_pack`'s `check()`): what `:Aineo office check` lists.
---
---@param host aineo.office_plugin.Host
---@param choice aineo.office_plugin.PackChoice
---@return aineo.office_pack.Problem[] problems
function M.check_pack(host, choice)
  refuse_another_version(host)
  return require('aineo.office_pack').check({
    name = choice.name,
    folders = pack_folders(),
    replaced_pieces = choice.replaced_pieces,
    lua_pattern_problem = host.lua_pattern_problem,
  })
end

--- The pack `choice.name`, loaded and checked (`aineo.office_pack`'s
--- `load()`): the default pack in place of one that cannot be used, `nil`
--- when that cannot be used either; and the problems met.
---
---@param host aineo.office_plugin.Host
---@param choice aineo.office_plugin.PackChoice
---@return aineo.office_pack.Pack|nil pack
---@return aineo.office_pack.Problem[] problems
function M.load_pack(host, choice)
  refuse_another_version(host)
  return require('aineo.office_pack').load({
    name = choice.name,
    folders = pack_folders(),
    replaced_pieces = choice.replaced_pieces,
    lua_pattern_problem = host.lua_pattern_problem,
  })
end

--- The lines that list what `pack` draws for each state of the office's
--- vocabulary, and its triggers (`aineo.office_pack`'s `describe_states()`).
---
---@param pack aineo.office_pack.Pack
---@return string[]
function M.describe_states(pack)
  return require('aineo.office_pack').describe_states(pack)
end

--- `problems` as items of the quickfix list, each at its file and line.
---
---@param problems aineo.office_pack.Problem[]
---@return table[]
function M.quickfix_items(problems)
  return require('aineo.office_pack').quickfix_items(problems)
end

--- Makes the pack `name` as a copy of the default pack in the folder
--- `into`/`<name>/` (`aineo.office_pack`'s `start_from_default()`).
---
---@param name string
---@param into string
---@return string|nil directory the new pack's folder; nil when it was not made
---@return string|nil refusal why it was not
function M.start_pack(name, into)
  return require('aineo.office_pack').start_from_default({
    name = name,
    folders = pack_folders(),
    into = into,
  })
end

--- The office's settings, `office.*` of aineo's configuration, each with its
--- default and its check, which aineo resolves from its sources as it does
--- its own; the Lua patterns of `office.commands` are checked by the host's
--- `lua_pattern_problem()`.
---
---@param host aineo.office_plugin.Host
---@return aineo.office_plugin.Setting[]
function M.settings(host)
  refuse_another_version(host)
  return require('aineo.office_plugin.settings').settings(host.lua_pattern_problem)
end

--- Reports the office's health under the heading `Office` (`:h health-dev`):
--- whether it can draw, when it shows by itself and the problems of the packs
--- found, with the resolved `office` settings; none when aineo's
--- configuration is wrong, and then only whether it can draw.
---
---@param host aineo.office_plugin.Host
---@param settings aineo.office.Settings|nil
function M.check_health(host, settings)
  refuse_another_version(host)
  require('aineo.office_plugin.health_report').report(
    settings,
    pack_folders(),
    host.lua_pattern_problem
  )
end

return M
