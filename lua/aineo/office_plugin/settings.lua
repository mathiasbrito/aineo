--- The office's settings, `office.*` of aineo's configuration: each one's
--- default and the check its value must pass. aineo resolves them from its
--- sources as it does its own (`aineo.config`'s `resolve_config()`), with
--- these defaults and checks.

local M = {}

--- Whether `value` is the name of a pack: letters, digits, `_` and `-`,
--- nothing that leads to another folder.
---
---@param value any
---@return boolean
local function is_pack_name(value)
  return type(value) == 'string' and value:match('^[%w_-]+$') ~= nil
end

--- Whether `value` names a pack of the office, or lists names for one to be
--- picked at random: a name, or a non-empty list of them.
---
---@param value any
---@return boolean
local function is_office_pack(value)
  if type(value) == 'string' then
    return is_pack_name(value)
  end
  return vim.islist(value) and #value > 0 and vim.iter(value):all(is_pack_name)
end

--- Whether `value` names art files for pieces of the office: a table of
--- piece names to non-empty file names.
---
---@param value any
---@return boolean
local function is_office_pieces(value)
  if type(value) ~= 'table' then
    return false
  end
  for name, file in pairs(value) do
    if type(name) ~= 'string' or type(file) ~= 'string' or file == '' then
      return false
    end
  end
  return true
end

--- Whether `value` is the idle time of the office: a whole number of
--- milliseconds of at least 1, or `false`, which turns the office off.
---
---@param value any
---@return boolean
local function is_idle_time(value)
  return value == false
    or (
      type(value) == 'number'
      and value >= 1
      and value ~= math.huge
      and value == math.floor(value)
    )
end

--- The classes of shell commands the office tells apart, in the order they are
--- tried.
local COMMAND_CLASSES = { 'tests', 'committing', 'searching', 'reading' }

--- Whether `value` is one match of a class of commands: plain words or a glob,
--- a non-empty string; or a table of a `lua_pattern` string and nothing else.
---
---@param value any
---@return boolean
local function is_command_match(value)
  if type(value) == 'string' then
    return value ~= ''
  end
  return type(value) == 'table'
    and type(value.lua_pattern) == 'string'
    and vim.tbl_count(value) == 1
end

--- The check of the classes of shell commands: whether a value is a table of
--- at most the four classes, each a list of matches, the Lua patterns among
--- them ones `lua_pattern_problem` finds no problem with. When a Lua pattern
--- is what is wrong, the check's second result says how.
---
---@param lua_pattern_problem fun(pattern: string): string|nil
---@return fun(value: any): boolean, string|nil
local function command_classes_check(lua_pattern_problem)
  return function(value)
    if type(value) ~= 'table' then
      return false
    end
    for class, matches in pairs(value) do
      if
        not vim.list_contains(COMMAND_CLASSES, class)
        or not vim.islist(matches)
        or not vim.iter(matches):all(is_command_match)
      then
        return false
      end
      for _, match in ipairs(matches) do
        local problem = type(match) == 'table' and lua_pattern_problem(match.lua_pattern)
        if problem then
          return false, ("the Lua pattern '%s': %s"):format(match.lua_pattern, problem)
        end
      end
    end
    return true
  end
end

---@class aineo.office_plugin.Setting
---@field name string the setting's full name in aineo's configuration, such as `office.pack`
---@field default any its value when no source gives one
---@field validator fun(value: any): boolean, string|nil the check its value must pass (`vim.validate`'s validator)
---@field expected string the words that describe what it expects

--- The office's settings, each with its default and its check; the Lua
--- patterns of `office.commands` are checked by `lua_pattern_problem`.
---
---@param lua_pattern_problem fun(pattern: string): string|nil
---@return aineo.office_plugin.Setting[]
function M.settings(lua_pattern_problem)
  return {
    {
      name = 'office.idle_ms',
      default = 180000,
      validator = is_idle_time,
      expected = 'a whole number of at least 1, or false',
    },
    {
      name = 'office.pack',
      default = 'default',
      validator = is_office_pack,
      expected = 'a name of letters, digits, _ and -, or a list of names',
    },
    {
      name = 'office.pieces',
      default = {},
      validator = is_office_pieces,
      expected = 'a table of piece names and art files',
    },
    {
      name = 'office.commands',
      default = {
        tests = {
          'make test',
          'make test_file',
          'npm test',
          'pytest',
          'go test',
          'cargo test',
          'busted',
          'mix test',
          'rspec',
        },
        committing = { 'git commit', 'git push', 'gh pr create' },
        searching = { 'rg', 'grep', 'git grep', 'find', 'fd', 'ag', 'ack' },
        reading = { 'cat', 'head', 'tail', 'less', 'bat', 'sed -n' },
      },
      validator = command_classes_check(lua_pattern_problem),
      expected = 'a table of tests, committing, searching and reading, each a list of matches: a non-empty string, or { lua_pattern = <pattern> }',
    },
  }
end

return M
