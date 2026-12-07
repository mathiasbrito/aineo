--- aineo's configuration as the composition root reads it, once for every file
--- of `aineo.entry` that needs a setting.

local office_host = require('aineo.entry.office_host')
local office_locator = require('aineo.entry.office_locator')

local M = {}

--- The office's settings (the office entry module's `settings()`), with
--- their defaults and checks; `nil` when the office is not installed or
--- cannot be used (`aineo.entry.office_locator`), which says nothing.
---
---@return aineo.config.OfficeSetting[]|nil
function M.office_settings()
  local office = office_locator.find()
  return office and office.settings(office_host.host())
end

--- aineo's configuration, resolved from `vim.g.aineo` and the options
--- `require('aineo').setup()` recorded (`aineo.config`'s `resolve_config()`),
--- the office's settings among them when the office is installed. Raises its
--- error naming the setting that is wrong.
---
---@return table
function M.resolved()
  local config = require('aineo.config')
  return (config.resolve_config(vim.g.aineo, config.recorded_setup_options(), M.office_settings()))
end

return M
