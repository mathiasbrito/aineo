--- Installs, in a child Neovim, a stand-in for the plugin aineo-office: the
--- folder `tests/helpers/office_stub/`, whose `lua/aineo_office/init.lua` is
--- an entry module of the office API that keeps what aineo hands it and asks
--- of it. aineo's suites run without aineo-office, so a test that needs an
--- office puts the stand-in on 'runtimepath' first.

local M = {}

local CHECKOUT = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h:h')

--- The folder of the stand-in plugin, which a test appends to 'runtimepath'.
M.FOLDER = vim.fs.joinpath(CHECKOUT, 'tests', 'helpers', 'office_stub')

--- The Lua that puts the stand-in on 'runtimepath' of the Neovim it runs in.
M.INSTALL = ('vim.opt.runtimepath:append(%q)'):format(M.FOLDER)

--- The Ex command that does the same, for a Neovim's start arguments
--- (`--cmd`), so that the stand-in is there before aineo starts.
M.INSTALL_COMMAND = 'set runtimepath+=' .. M.FOLDER

--- The Lua expression that gives, in the child, the stand-in's module once
--- aineo has loaded it, without loading it; `nil` before.
local LOADED = "package.loaded['aineo_office']"

--- Puts the stand-in on 'runtimepath' in `child`, with `answers` as what it
--- answers in place of its own (the module's `answers`); given answers load
--- the module at once.
---
---@param child table
---@param answers? table
function M.install(child, answers)
  child.lua(M.INSTALL)
  if answers then
    child.lua([[require('aineo_office').answers = ...]], { answers })
  end
end

--- What the stand-in has been handed and asked in `child` (the module's
--- `told`); `vim.NIL` before aineo loaded it.
---
---@param child table
---@return table
function M.told(child)
  return child.lua_get(('(%s or {}).told'):format(LOADED))
end

--- How many offices the stand-in has made in `child`: none before aineo
--- loaded it.
---
---@param child table
---@return integer
function M.offices_made(child)
  return child.lua_get(('((%s or {}).told or { made = 0 }).made'):format(LOADED))
end

--- The Lua expression that gives, in `child`, the tab handed to the last
--- office the stand-in made.
M.LAST_TAB = LOADED .. '.last_tab'

--- What the tab handed to the last office the stand-in made gives now, asked
--- for its transcript: the path of the transcript of the session the office
--- acts out, and when the tab began following that session.
---
---@param child table
---@return string|nil path
---@return number|nil since
function M.transcript_asked(child)
  local asked = child.lua_get(('{ %s.transcript() }'):format(M.LAST_TAB))
  return asked[1], asked[2]
end

return M
