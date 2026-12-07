--- Counts the event loop's handles open in a child Neovim, for the suites
--- that check a home starts no timer or file watch it does not stop.

local M = {}

--- The number of handles of the kind `kind` (`'timer'`, `'fs_event'`) open in
--- the child.
---
---@param child table
---@param kind string
---@return integer
function M.open_handles(child, kind)
  return child.lua_get(
    [[(function(kind)
      local count = 0
      vim.uv.walk(function(handle)
        if handle:get_type() == kind and not handle:is_closing() then
          count = count + 1
        end
      end)
      return count
    end)(...)]],
    { kind }
  )
end

return M
