--- How the layout lies for the editor's life: the orientation the user chose
--- with `:Aineo layout vertical`, `horizontal` or `auto`, else the one the
--- setting `layout.orientation` names. Every tab's layout is handed it with
--- each arrangement, so a tab opened later, a restore and a reopened window
--- all lie so.

local settings = require('aineo.entry.settings')

local M = {}

--- The orientation the user chose, nil until they choose one.
---@type aineo.layout.OrientationSetting?
local chosen = nil

--- How the layout lies now.
---
---@param config? table the resolved configuration; read from the settings when not given
---@return aineo.layout.OrientationSetting
function M.current(config)
  return chosen or (config or settings.resolved()).layout.orientation
end

--- Records `orientation` as the one the user chose, which lasts for the
--- editor's life and wins over the setting.
---
---@param orientation aineo.layout.OrientationSetting
function M.choose(orientation)
  chosen = orientation
end

return M
