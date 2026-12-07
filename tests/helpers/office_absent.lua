--- Makes a child Neovim one in which the office is not installed, as when the
--- plugin aineo-office is not on 'runtimepath': every module of the office
--- (`aineo_office` and the modules under it) is found by no searcher, so
--- `require()` of one fails as for a module that does not exist, even with
--- the stand-in of `tests/helpers/office_stub.lua` on 'runtimepath'.

local M = {}

--- What aineo tells the user, in one line, when the office is not installed.
M.NOT_INSTALLED =
  'aineo: the office is a plugin of its own, aineo-office, and it is not installed: :help aineo-office'

--- The Lua that hides the office's modules from every searcher of the
--- Neovim it runs in.
M.HIDE = [[
  for index, searcher in ipairs(package.loaders) do
    package.loaders[index] = function(name)
      if name:match('^aineo_office') then
        return '\n\tno office module here: aineo-office is not installed'
      end
      return searcher(name)
    end
  end
]]

--- Hides the office's modules in `child` (`HIDE`).
---
---@param child table
function M.hide(child)
  child.lua(M.HIDE)
end

return M
