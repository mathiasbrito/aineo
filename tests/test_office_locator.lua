local MiniTest = require('mini.test')
local children = dofile('tests/helpers/child.lua')
local office_absent = dofile('tests/helpers/office_absent.lua')
local office_stub = dofile('tests/helpers/office_stub.lua')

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

--- What aineo's locator of the office finds in the child: the version of the
--- entry module found and whether it is the stand-in, or `vim.NIL`, and the
--- line that says why none is.
local FOUND = [[(function()
  local entry, why = require('aineo.entry').find_office()
  return { version = entry and entry.api_version, stand_in = entry and entry.is_stand_in, why = why }
end)()]]

T['the office locator'] = MiniTest.new_set()

T['the office locator']['finds the entry module aineo_office on the runtime path'] = function()
  office_stub.install(child)

  eq(child.lua_get(FOUND), { version = 1, stand_in = true })
end

T['the office locator']['finds no office in a module of aineo’s own namespace'] = function()
  child.lua([[package.preload['aineo.office_plugin'] = function()
    return { api_version = 1 }
  end]])

  eq(child.lua_get(FOUND), { why = office_absent.NOT_INSTALLED })
end

T['the office locator']['says in one line that the office is not installed when it is not'] = function()
  office_absent.hide(child)

  eq(child.lua_get(FOUND), { why = office_absent.NOT_INSTALLED })
end

T['the office locator']['refuses an entry module of another version, in one line naming both'] = function()
  child.lua([[package.preload['aineo_office'] = function()
    return { api_version = 2 }
  end]])

  eq(child.lua_get(FOUND), {
    why = 'aineo: aineo-office speaks version 2 of the office API, and this aineo speaks version 1: update the one that is older: :help aineo-office',
  })
end

T['the office locator']['says in one line why an office that is installed cannot be loaded'] = function()
  child.lua([[package.preload['aineo_office'] = function()
    error('the office is broken', 0)
  end]])

  eq(child.lua_get(FOUND), {
    why = 'aineo: aineo-office is installed but cannot be loaded: the office is broken',
  })
end

T['the office locator']['says why an office that is installed cannot be loaded each time it is looked for'] = function()
  child.lua([[package.preload['aineo_office'] = function()
    error('the office is broken', 0)
  end]])
  child.lua([[require('aineo.entry').find_office()]])

  eq(child.lua_get(FOUND), {
    why = 'aineo: aineo-office is installed but cannot be loaded: the office is broken',
  })
end

T['the office locator']['refuses an entry module that gives no table, in one line naming its version as none'] = function()
  child.lua([[package.preload['aineo_office'] = function() end]])

  eq(child.lua_get(FOUND), {
    why = 'aineo: aineo-office speaks version nil of the office API, and this aineo speaks version 1: update the one that is older: :help aineo-office',
  })
end

--- The names of the office's modules the child has loaded, sorted.
local OFFICE_MODULES_LOADED = [[(function()
  local names = vim.tbl_filter(function(name)
    return name:match('^aineo_office') ~= nil or name:match('^aineo%.office') ~= nil
  end, vim.tbl_keys(package.loaded))
  table.sort(names)
  return names
end)()]]

T['loading aineo'] = MiniTest.new_set()

T['loading aineo']['with its setup and its API loads no module of the office'] = function()
  child.lua([[require('aineo').setup({ office = { pack = 'default' } })]])

  eq(child.lua_get(OFFICE_MODULES_LOADED), {})
end

T['loading aineo']['with the body of its composition root loads no module of the office'] = function()
  child.lua([[require('aineo.entry')]])

  eq(child.lua_get(OFFICE_MODULES_LOADED), {})
end

T['loading aineo']['loads the office’s entry module when the office is first looked for'] = function()
  office_stub.install(child)
  child.lua([[require('aineo.entry').find_office()]])

  eq(child.lua_get(OFFICE_MODULES_LOADED), { 'aineo_office' })
end

return T
