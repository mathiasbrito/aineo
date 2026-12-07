local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

--- The homes of the office, its entry module among them: the office reaches
--- aineo through the host it is handed, and aineo reaches the office through
--- the entry module alone.
local OFFICE_HOMES = {
  office = true,
  office_pack = true,
  office_scene = true,
  office_states = true,
  office_plugin = true,
}

--- The office's entry module, the one office module aineo names.
local ENTRY_MODULE = 'aineo.office_plugin'

--- The one file of aineo that names the entry module: the locator.
local LOCATOR = 'lua/aineo/entry/office_locator.lua'

--- The Lua files under `folders`, as paths from the checkout's root, sorted.
---
---@param folders string[]
---@return string[]
local function lua_files_under(folders)
  local paths = {}
  for _, folder in ipairs(folders) do
    for name, type in vim.fs.dir(folder, { depth = math.huge }) do
      if type == 'file' and name:match('%.lua$') then
        table.insert(paths, vim.fs.joinpath(folder, name))
      end
    end
  end
  table.sort(paths)
  return paths
end

--- The lines of the file at `path` that are code: a line that is a comment
--- alone is left out.
---
---@param path string
---@return string[]
local function code_lines_of(path)
  return vim.tbl_filter(function(line)
    return not line:match('^%s*%-%-')
  end, vim.fn.readfile(path))
end

--- The aineo module names `line` holds as string literals, quoted or in long
--- brackets: what a `require` of one would be handed, whether the name is
--- written in the call, kept in a constant or a table first, or split from
--- the call across lines. A name made by concatenation is not seen.
---
---@param line string
---@return string[]
local function aineo_modules_named_in(line)
  local names = {}
  for name in line:gmatch('[\'"](aineo%.[%w_.]+)[\'"]') do
    table.insert(names, name)
  end
  for name in line:gmatch('%[=*%[(aineo%.[%w_.]+)%]=*%]') do
    table.insert(names, name)
  end
  return names
end

--- The aineo home a module name belongs to, `aineo` for the plugin's own
--- `require('aineo')`; nil for a module that is not aineo's.
---
---@param name string
---@return string|nil
local function home_of(name)
  if name == 'aineo' then
    return 'aineo'
  end
  return name:match('^aineo%.([%w_]+)')
end

--- Whether `path` is a file of the office.
---
---@param path string
---@return boolean
local function is_office_file(path)
  local home = path:match('^lua/aineo/([%w_]+)/')
  return home ~= nil and OFFICE_HOMES[home] == true
end

--- Each module a file of the office names that is aineo's and outside the
--- office's homes, as `<path>: <module>`.
---
---@return string[]
local function aineo_modules_named_by_the_office()
  local reaching_out = {}
  for _, path in ipairs(lua_files_under({ 'lua/aineo' })) do
    if is_office_file(path) then
      for _, line in ipairs(code_lines_of(path)) do
        for _, name in ipairs(aineo_modules_named_in(line)) do
          local home = home_of(name)
          if home and not OFFICE_HOMES[home] then
            table.insert(reaching_out, path .. ': ' .. name)
          end
        end
      end
    end
  end
  return reaching_out
end

--- Each office module a file of aineo outside the office names in its code,
--- as `<path>: <module>`, but for the entry module in the locator.
---
---@return string[]
local function office_modules_named_outside_the_locator()
  local reaching_in = {}
  for _, path in ipairs(lua_files_under({ 'lua', 'plugin' })) do
    if not is_office_file(path) then
      for _, line in ipairs(code_lines_of(path)) do
        for _, name in ipairs(aineo_modules_named_in(line)) do
          local is_the_locators = path == LOCATOR and name == ENTRY_MODULE
          if OFFICE_HOMES[home_of(name)] and not is_the_locators then
            table.insert(reaching_in, path .. ': ' .. name)
          end
        end
      end
    end
  end
  return reaching_in
end

T['the office'] = MiniTest.new_set()

T['the office']['names no aineo module outside its own homes'] = function()
  eq(aineo_modules_named_by_the_office(), {})
end

T['aineo'] = MiniTest.new_set()

T['aineo']['names no office module but the entry module, and that in the locator alone'] = function()
  eq(office_modules_named_outside_the_locator(), {})
end

return T
