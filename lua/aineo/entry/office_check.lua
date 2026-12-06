--- What `:Aineo office check [name]` does: checks an office pack and lists
--- what is wrong with it in the quickfix list, each problem at its file and
--- line (the office entry module's `check_pack()`). It needs no aineo tab: a
--- pack is files.

local office_host = require('aineo.entry.office_host')
local office_locator = require('aineo.entry.office_locator')
local offices = require('aineo.entry.office')

local M = {}

--- Checks the pack `name`, or, when none is given, the pack the setting
--- `office.pack` names, with the art files of the setting `office.pieces`
--- over its pieces. Lists its problems in the quickfix list and opens it; a
--- pack with none is told so. When the office is not installed, tells the
--- user so in one line and checks nothing.
---
---@param name? string
function M.check(name)
  local office = office_locator.find_or_tell()
  if not office then
    return
  end
  local settings = offices.settings()
  local checked = name or offices.chosen_pack_name()
  local problems = office.check_pack(office_host.host(), {
    name = checked,
    replaced_pieces = settings.pieces,
  })
  if #problems == 0 then
    vim.notify(
      ('aineo: the office pack “%s” has no problem'):format(checked),
      vim.log.levels.INFO
    )
    return
  end
  vim.fn.setqflist({}, ' ', {
    title = ('aineo office check %s'):format(checked),
    items = office.quickfix_items(problems),
  })
  vim.cmd.copen()
end

--- The names of the packs found on the folders packs are in; none, without a
--- word, when the office is not installed.
---
---@return string[]
function M.pack_names()
  local office = office_locator.find()
  return office and office.pack_names() or {}
end

return M
