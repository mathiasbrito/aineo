local MiniTest = require('mini.test')
local office_host = dofile('tests/helpers/office_host.lua')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

--- The host aineo hands the office, but speaking another version of the API.
---
---@return aineo.office_plugin.Host
local function host_of_version_2()
  return vim.tbl_extend('force', office_host.host(), { api_version = 2 })
end

--- What the office says, in one line, when it is handed a host of version 2.
local REFUSES_VERSION_2 =
  'aineo-office: aineo hands it version 2 of the office API, and it speaks version 1: update the one that is older: :help aineo-office'

T['the office entry module'] = MiniTest.new_set()

T['the office entry module']['speaks version 1 of the office API'] = function()
  eq(require('aineo.office_plugin').api_version, 1)
end

T['the office entry module']['refuses to make an office from a host of another version, in one line'] = function()
  MiniTest.expect.error(function()
    require('aineo.office_plugin').new_office(host_of_version_2(), {})
  end, vim.pesc(REFUSES_VERSION_2))
end

return T
