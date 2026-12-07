local MiniTest = require('mini.test')

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

--- The office's entry module, the one module of the plugin aineo-office that
--- aineo names.
local ENTRY_MODULE = 'aineo_office'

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

--- The office's module names `line` holds as string literals, quoted or in
--- long brackets: `aineo_office` and the modules under it, and the names the
--- office had inside aineo's namespace (`aineo.office`, `aineo.office_pack`,
--- …). What a `require` of one would be handed, whether the name is written
--- in the call, kept in a constant or a table first, or split from the call
--- across lines. A name made by concatenation is not seen.
---
---@param line string
---@return string[]
local function office_modules_named_in(line)
  local names = {}
  for _, pattern in ipairs({
    '[\'"](aineo_office[%w_.]*)[\'"]',
    '[\'"](aineo%.office[%w_.]*)[\'"]',
    '%[=*%[(aineo_office[%w_.]*)%]=*%]',
    '%[=*%[(aineo%.office[%w_.]*)%]=*%]',
  }) do
    for name in line:gmatch(pattern) do
      table.insert(names, name)
    end
  end
  return names
end

--- Each office module a file of aineo names in its code, as
--- `<path>: <module>`, but for the entry module in the locator.
---
---@return string[]
local function office_modules_named_outside_the_locator()
  local reaching_in = {}
  for _, path in ipairs(lua_files_under({ 'lua', 'plugin' })) do
    for _, line in ipairs(code_lines_of(path)) do
      for _, name in ipairs(office_modules_named_in(line)) do
        if not (path == LOCATOR and name == ENTRY_MODULE) then
          table.insert(reaching_in, path .. ': ' .. name)
        end
      end
    end
  end
  return reaching_in
end

T['aineo'] = MiniTest.new_set()

T['aineo']['names no office module but the entry module, and that in the locator alone'] = function()
  eq(office_modules_named_outside_the_locator(), {})
end

return T
