local MiniTest = require('mini.test')
local children = dofile('tests/helpers/child.lua')

local eq = MiniTest.expect.equality

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({
  hooks = {
    pre_case = function()
      children.restart(child)
    end,
    post_once = child.stop,
  },
})

T['the host aineo hands the office'] = MiniTest.new_set()

T['the host aineo hands the office']['speaks version 1 of the office API'] = function()
  eq(child.lua_get([[require('aineo.entry').office_host().api_version]]), 1)
end

T['the host aineo hands the office']['carries the check of a Lua pattern aineo makes of its settings'] = function()
  eq(
    child.lua_get([[require('aineo.entry').office_host().lua_pattern_problem('^make%s+test')]]),
    vim.NIL
  )
  eq(
    child.lua_get([[type(require('aineo.entry').office_host().lua_pattern_problem('.-.-x'))]]),
    'string'
  )
end

T['the host aineo hands the office']['carries the cover and the transcript follower, loading neither until one is called'] = function()
  child.lua([[_G.host = require('aineo.entry').office_host()]])

  eq(
    child.lua_get([[{
      cover = vim.fn.sort(vim.tbl_keys(_G.host.cover)),
      follow = type(_G.host.follow_transcript),
      cover_loaded = package.loaded['aineo.cover'] ~= nil,
      transcript_loaded = package.loaded['aineo.transcript'] ~= nil,
    }]]),
    {
      cover = { 'area_holds', 'close', 'covers', 'open', 'place', 'window_under' },
      follow = 'function',
      cover_loaded = false,
      transcript_loaded = false,
    }
  )
end

T['the host aineo hands the office']['carries the clock, the random pick and the name of aineo’s report tool'] = function()
  eq(
    child.lua_get([[(function()
      local host = require('aineo.entry').office_host()
      return {
        clock = type(host.clock()),
        pick = host.random(1),
        report_tool = host.report_tool() == require('aineo.mcp').report_tool_name(),
      }
    end)()]]),
    { clock = 'number', pick = 1, report_tool = true }
  )
end

return T
