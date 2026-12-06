--- The office's own part of `:checkhealth aineo`: whether it can draw, when
--- it shows by itself and the problems of the packs found.

local M = {}

--- The names of the packs the report tells of: those the setting `office.pack`
--- names, in its order, then the others found, by name; each once.
---
---@param chosen string[] the names `office.pack` gives
---@param found aineo.office_pack.FoundPack[]
---@return string[]
local function office_pack_names_in_order(chosen, found)
  local names = {}
  for _, name in ipairs(chosen) do
    if not vim.tbl_contains(names, name) then
      table.insert(names, name)
    end
  end
  for _, pack in ipairs(found) do
    if not vim.tbl_contains(names, pack.name) then
      table.insert(names, pack.name)
    end
  end
  return names
end

--- Reports the problems of the pack `name`: no problem, or how many and the
--- command that lists them; the pack's folder is `directory`.
---
---@param name string
---@param directory string
---@param is_chosen boolean whether `office.pack` names the pack
---@param problems_count integer
local function report_office_pack(name, directory, is_chosen, problems_count)
  local place = ('the office pack “%s” in %s%s'):format(
    name,
    directory,
    is_chosen and ', named by office.pack,' or ''
  )
  if problems_count == 0 then
    vim.health.ok(('%s has no problem'):format(place))
    return
  end
  vim.health.warn(
    ('%s has %s: :Aineo office check %s lists them'):format(
      place,
      problems_count == 1 and '1 problem' or ('%d problems'):format(problems_count),
      name
    ),
    'Fix what the check lists: :help |aineo-office-packs|'
  )
end

--- Reports the office packs found on `folders`, each with the number of its
--- problems, the packs `office.pack` names first, a pack it names that is not
--- found, and the art files of `office.pieces` that cannot be used; the Lua
--- patterns of a pack's triggers are checked by `lua_pattern_problem`.
---
---@param settings aineo.office.Settings the resolved `office` settings
---@param folders string[] the folders packs are in
---@param lua_pattern_problem fun(pattern: string): string|nil
local function check_office_packs(settings, folders, lua_pattern_problem)
  local office_pack = require('aineo.office_pack')
  local found = office_pack.find(folders)
  local chosen = type(settings.pack) == 'table' and settings.pack or { settings.pack }
  local directories = {}
  for _, pack in ipairs(found) do
    directories[pack.name] = pack.directory
  end
  vim.health.info(#found == 1 and '1 office pack found' or ('%d office packs found'):format(#found))
  for _, name in ipairs(office_pack_names_in_order(chosen, found)) do
    local is_chosen = vim.tbl_contains(chosen, name)
    local problems = office_pack.check({
      name = name,
      folders = folders,
      replaced_pieces = name == chosen[1] and settings.pieces or nil,
      lua_pattern_problem = lua_pattern_problem,
    })
    local own = vim.tbl_filter(function(problem)
      return problem.pack ~= 'office.pieces'
    end, problems)
    if directories[name] then
      report_office_pack(name, directories[name], is_chosen, #own)
    else
      vim.health.warn(
        ('office.pack names “%s”, which is not found, so the office draws the default pack: :Aineo office check %s'):format(
          name,
          name
        ),
        'Install the pack, or make one with :Aineo office new: :help |aineo-office-packs|'
      )
    end
    for _, problem in ipairs(problems) do
      if problem.pack == 'office.pieces' then
        local line = problem.line and (':%d'):format(problem.line) or ''
        vim.health.warn(
          ('office.pieces: %s%s: %s'):format(problem.path, line, problem.message),
          'Fix the art file, or leave the piece out of office.pieces: :help |aineo-config-office.pieces|'
        )
      end
    end
  end
end

--- Reports, under the heading `Office`, whether the office can draw
--- ('termguicolors' on, an error when off, and an error when 'ambiwidth' is
--- `double`: it does not show then) and, while the configuration is valid,
--- when it shows by itself, from `office.idle_ms`, and the packs found on
--- `folders` (`check_office_packs()`).
---
---@param settings aineo.office.Settings|nil the resolved `office` settings, `nil` when the configuration is wrong
---@param folders string[] the folders packs are in
---@param lua_pattern_problem fun(pattern: string): string|nil
function M.report(settings, folders, lua_pattern_problem)
  vim.health.start('Office')
  if vim.o.termguicolors then
    vim.health.ok("'termguicolors' is on: the office draws its pixels")
  else
    vim.health.error(
      "'termguicolors' is off, so the office does not show",
      "Set 'termguicolors' in your configuration, as a terminal that draws true colours allows: :help aineo-office"
    )
  end
  if vim.o.ambiwidth == 'double' then
    vim.health.error(
      "'ambiwidth' is double, so the office does not show",
      "Set 'ambiwidth' to single: the office draws half blocks, which 'ambiwidth' double makes two cells wide: :help aineo-office"
    )
  end
  if not settings then
    return
  end
  local idle_ms = settings.idle_ms
  if idle_ms then
    vim.health.info(
      ('the office shows by itself after %g s without the cursor in the panes column (office.idle_ms), and for :Aineo office and \\O: :help |aineo-office|'):format(
        idle_ms / 1000
      )
    )
  else
    vim.health.info(
      'the office shows only for :Aineo office and \\O (office.idle_ms is false): :help |aineo-office|'
    )
  end
  check_office_packs(settings, folders, lua_pattern_problem)
end

return M
