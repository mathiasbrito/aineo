--- The host aineo hands the office (`aineo.office_plugin.Host`), for the
--- suites that make an office, a tracker or a pack of their own: aineo builds
--- it (`aineo.entry`'s `office_host()`), in the test's Neovim with `host()`, in
--- a child's from `SOURCE`.

local M = {}

--- The Lua expression that gives, in a child Neovim, the host aineo hands the
--- office.
M.SOURCE = "require('aineo.entry').office_host()"

--- The host aineo hands the office, made in the test's own Neovim.
---
---@return aineo.office_plugin.Host
function M.host()
  return require('aineo.entry').office_host()
end

return M
