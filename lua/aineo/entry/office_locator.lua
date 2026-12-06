--- Where aineo finds the office, in the composition root: the office is a
--- plugin of its own, aineo-office, and aineo reaches it only through its
--- entry module, required the first time it is needed and never at startup,
--- so that a plugin manager that loads a plugin when one of its modules is
--- required loads the office then. Every command of the office, the health
--- check and the configuration go through `find()`.

local office_host = require('aineo.entry.office_host')

local M = {}

--- The office's entry module, the one module of the office aineo requires.
local ENTRY_MODULE = 'aineo.office_plugin'

--- What is told, in one line, when the office is not installed.
local NOT_INSTALLED =
  'aineo: the office is a plugin of its own, aineo-office, and it is not installed: :help aineo-office'

--- What is told, in one line, when the office is installed but its entry
--- module raises an error as it loads: the error's first line.
local CANNOT_BE_LOADED = 'aineo: aineo-office is installed but cannot be loaded: %s'

--- What is told, in one line, when the entry module speaks another version of
--- the office API than aineo.
local ANOTHER_VERSION =
  'aineo: aineo-office speaks version %s of the office API, and this aineo speaks version %d: update the one that is older: :help aineo-office'

--- Whether `failure`, the error `require()` raised, says that no searcher
--- found the entry module itself, as for a plugin that is not installed.
---
---@param failure string
---@return boolean
local function is_not_found(failure)
  return failure:find(("module '%s' not found"):format(ENTRY_MODULE), 1, true) ~= nil
end

--- The line that told why the entry module cannot be loaded, the first time
--- its loader raised; `nil` until then. Lua's `require` remembers a module
--- whose loader raised only as "loop or previous error", so the cause is kept
--- here and told each time.
---@type string|nil
local load_failure

--- The office's entry module, required the first time it is asked for; `nil`
--- when the office is not installed, cannot be loaded or speaks another
--- version of the office API than aineo's host
--- (`aineo.entry.office_host`'s `API_VERSION`), with the line that says which
--- and whether the office is installed. An entry module that is no table
--- speaks no version, `nil`. Once its loader has raised, the line that told
--- its error is given each time.
---
---@return table|nil entry the module `aineo.office_plugin`
---@return string|nil why one line, when there is no entry module
---@return boolean is_installed whether the entry module was found, usable or not
function M.find()
  if load_failure then
    return nil, load_failure, true
  end
  local loaded, entry = pcall(require, ENTRY_MODULE)
  if not loaded then
    local failure = tostring(entry)
    if is_not_found(failure) then
      return nil, NOT_INSTALLED, false
    end
    load_failure = CANNOT_BE_LOADED:format(failure:match('^[^\n]*'))
    return nil, load_failure, true
  end
  local version = type(entry) == 'table' and entry.api_version or nil
  if version ~= office_host.API_VERSION then
    return nil, ANOTHER_VERSION:format(tostring(version), office_host.API_VERSION), true
  end
  return entry, nil, true
end

--- The office's entry module, as `find()` gives it; when there is none, the
--- user is told why, as a warning, and `nil` is returned.
---
---@return table|nil entry
function M.find_or_tell()
  local entry, why = M.find()
  if not entry then
    vim.notify(why, vim.log.levels.WARN)
  end
  return entry
end

return M
