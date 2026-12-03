local MiniTest = require('mini.test')
local children = dofile('tests/helpers/child.lua')

local eq = MiniTest.expect.equality

local child = MiniTest.new_child_neovim()

--- How long a case waits for the explorer to follow the editor, in ms.
local WAIT_MS = 5000

--- The Lua that has the editor say it lacks the event `BufModifiedSet`, as
--- Neovim does after 0.12; every other question goes to the editor.
local WITHOUT_BUFFER_MODIFIED_SET = [[
  local exists = vim.fn.exists
  vim.fn.exists = function(name)
    if name == '##BufModifiedSet' then
      return 0
    end
    return exists(name)
  end
]]

--- The Lua that starts an explorer of the fake repository `/repo`, shown in
--- the current window, and opens the file `a.txt` it lists in a window of
--- its own, without unsaved edits.
local START_EXPLORER = [[
  local fake_explorer = dofile('tests/helpers/fake_explorer.lua')
  _G.explorer = fake_explorer.new(fake_explorer.new_world())
  vim.api.nvim_win_set_buf(0, _G.explorer.buffer())
  vim.cmd('botright split')
  vim.cmd('edit /repo/a.txt')
  _G.explorer.refresh()
]]

--- The Lua that answers whether the explorer shows the mark of unsaved edits.
local SHOWS_UNSAVED_MARK = [[
  local marks = vim.api.nvim_buf_get_extmarks(
    _G.explorer.buffer(),
    vim.api.nvim_create_namespace('aineo.explorer'),
    0,
    -1,
    { details = true }
  )
  for _, mark in ipairs(marks) do
    for _, chunk in ipairs(mark[4].virt_text or {}) do
      if chunk[1]:find('●', 1, true) then
        return true
      end
    end
  end
  return false
]]

--- The Lua that answers how many autocommands the explorer's own group holds
--- for `BufModifiedSet`.
local BUFFER_MODIFIED_SET_AUTOCOMMANDS = [[
  return #vim.api.nvim_get_autocmds({
    group = 'aineo.explorer.' .. _G.explorer.buffer(),
    event = 'BufModifiedSet',
  })
]]

--- Starts the child, with the explorer, as an editor with or without the
--- event `BufModifiedSet`.
---
---@param without_buffer_modified_set boolean
local function start_child(without_buffer_modified_set)
  children.restart(child)
  if without_buffer_modified_set then
    child.lua(WITHOUT_BUFFER_MODIFIED_SET)
  end
  child.lua(START_EXPLORER)
end

--- Whether the explorer shows the mark of unsaved edits, once it does or
--- the wait is over.
---
---@return boolean
local function waits_for_unsaved_mark()
  return vim.wait(WAIT_MS, function()
    return child.lua(SHOWS_UNSAVED_MARK)
  end, 20)
end

local T = MiniTest.new_set({
  hooks = {
    post_once = function()
      pcall(child.stop)
    end,
  },
})

T['an editor without BufModifiedSet'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      start_child(true)
    end,
  },
})

T['an editor without BufModifiedSet']['has the explorer follow the editor by no autocommand of that event'] = function()
  eq(child.lua(BUFFER_MODIFIED_SET_AUTOCOMMANDS), 0)
end

T['an editor without BufModifiedSet']['draws the unsaved mark after a file as it is typed into'] = function()
  eq(child.lua(SHOWS_UNSAVED_MARK), false)

  child.type_keys('ix<Esc>')

  eq(waits_for_unsaved_mark(), true)
end

T['an editor without BufModifiedSet']['takes the mark away as the edit is undone'] = function()
  child.type_keys('ix<Esc>')
  waits_for_unsaved_mark()

  child.type_keys('u')

  eq(
    vim.wait(WAIT_MS, function()
      return not child.lua(SHOWS_UNSAVED_MARK)
    end, 20),
    true
  )
end

T['an editor with BufModifiedSet'] = MiniTest.new_set({
  hooks = {
    pre_case = function()
      start_child(false)
    end,
  },
})

T['an editor with BufModifiedSet']['has the explorer follow the editor by that event'] = function()
  eq(child.lua(BUFFER_MODIFIED_SET_AUTOCOMMANDS), 1)
end

T['an editor with BufModifiedSet']['draws the unsaved mark after a file as it is typed into'] = function()
  child.type_keys('ix<Esc>')

  eq(waits_for_unsaved_mark(), true)
end

return T
