--- aineo's configuration home, `require('aineo.config')`. It reads no editor
--- state: it keeps the options `require('aineo').setup()` records, and
--- resolves the configuration from the sources it is handed.

local M = {}

--- What is wrong with the Lua pattern `pattern` as a match of a class of
--- commands: Lua cannot read it whole, or it repeats (`*`, `+`, `-`, `?`) more
--- than once. `nil` when nothing is. The walk that tells is loaded when first
--- asked, so that starting the editor loads only this file.
---
---@param pattern string
---@return string|nil problem
function M.lua_pattern_problem(pattern)
  return require('aineo.config.lua_pattern').problem(pattern)
end

local recorded_setup_options = {}

--- Whether `value` is a prefix, of Normal-mode keys or of Terminal-mode and
--- Insert-mode keys: a non-empty string, or `false` for no prefix at all. An
--- empty prefix would map the keys that follow it, such as `i` and `o`,
--- themselves.
---
---@param value any
---@return boolean
local function is_prefix(value)
  return (type(value) == 'string' and value ~= '') or value == false
end

--- Whether `value` is a command: a list of at least one string.
---
---@param value any
---@return boolean
local function is_command(value)
  return vim.islist(value)
    and #value > 0
    and vim.iter(value):all(function(word)
      return type(word) == 'string'
    end)
end

--- Whether `value` is a share of the screen: a number strictly between 0 and 1.
---
---@param value any
---@return boolean
local function is_share(value)
  return type(value) == 'number' and value > 0 and value < 1
end

--- Whether `value` names a branch as the git of the user's repository reads
--- a name: a non-empty string.
---
---@param value any
---@return boolean
local function is_branch_name(value)
  return type(value) == 'string' and value ~= ''
end

--- Whether `value` is a positive count, of commits or of milliseconds: a
--- whole number of at least 1.
---
---@param value any
---@return boolean
local function is_positive_count(value)
  return type(value) == 'number'
    and value >= 1
    and value ~= math.huge
    and value == math.floor(value)
end

--- Whether `value` is an explorer column's width: a whole number of at least 1,
--- a count of columns, or a share of the screen's width (`is_share()`).
---
---@param value any
---@return boolean
local function is_explorer_width(value)
  return is_positive_count(value) or is_share(value)
end

--- Whether `value` names a model Claude Code takes: a non-empty string.
---
---@param value any
---@return boolean
local function is_model_name(value)
  return type(value) == 'string' and value ~= ''
end

--- The efforts Claude Code's `--effort` takes, from the least to the most.
local EXPLAIN_EFFORTS = { 'low', 'medium', 'high', 'xhigh', 'max' }

--- Whether `value` is an effort Claude Code takes (`EXPLAIN_EFFORTS`).
---
---@param value any
---@return boolean
local function is_effort(value)
  return vim.list_contains(EXPLAIN_EFFORTS, value)
end

--- Whether `value` is the words that open a prompt: a non-empty string.
---
---@param value any
---@return boolean
local function is_prompt(value)
  return type(value) == 'string' and value ~= ''
end

--- The most spaces a title of the tab line may be padded with either side.
local MOST_PADDING = 8

--- Whether `value` is a count of padding spaces: a whole number from 0 to
--- `MOST_PADDING`.
---
---@param value any
---@return boolean
local function is_padding(value)
  return type(value) == 'number'
    and value >= 0
    and value <= MOST_PADDING
    and value == math.floor(value)
end

--- The values of `layout.claude_side`: the side of the screen Claude Code's
--- terminal is on, the panes on the other and the file column between.
local CLAUDE_SIDES = { 'left', 'right' }

--- Whether `value` names a side Claude Code's terminal can be on.
---
---@param value any
---@return boolean
local function is_claude_side(value)
  return vim.list_contains(CLAUDE_SIDES, value)
end

--- The values of `layout.orientation`: how the layout lies, in columns side
--- by side, in bands stacked from top to bottom, or in bands while the
--- screen is taller than wide.
local ORIENTATIONS = { 'auto', 'horizontal', 'vertical' }

--- Whether `value` names how the layout lies.
---
---@param value any
---@return boolean
local function is_orientation(value)
  return vim.list_contains(ORIENTATIONS, value)
end

--- Whether `value` names where the explorer column is: a side of the screen,
--- or `false` for none.
---
---@param value any
---@return boolean
local function is_explorer_column(value)
  return value == false or is_claude_side(value)
end

--- The values of `find.picker`: `auto`, which takes the first third-party
--- picker installed, and the name of each picker that can be forced.
local FIND_PICKERS = { 'auto', 'snacks', 'fzf-lua', 'telescope', 'mini.pick' }

--- Whether `value` names a file picker the file finder can use, or `auto`.
---
---@param value any
---@return boolean
local function is_find_picker(value)
  return vim.list_contains(FIND_PICKERS, value)
end

--- Whether `value` is the name of a pack: letters, digits, `_` and `-`,
--- nothing that leads to another folder.
---
---@param value any
---@return boolean
local function is_pack_name(value)
  return type(value) == 'string' and value:match('^[%w_-]+$') ~= nil
end

--- Whether `value` names a pack of the office, or lists names for one to be
--- picked at random: a name, or a non-empty list of them.
---
---@param value any
---@return boolean
local function is_office_pack(value)
  if type(value) == 'string' then
    return is_pack_name(value)
  end
  return vim.islist(value) and #value > 0 and vim.iter(value):all(is_pack_name)
end

--- Whether `value` names art files for pieces of the office: a table of
--- piece names to non-empty file names.
---
---@param value any
---@return boolean
local function is_office_pieces(value)
  if type(value) ~= 'table' then
    return false
  end
  for name, file in pairs(value) do
    if type(name) ~= 'string' or type(file) ~= 'string' or file == '' then
      return false
    end
  end
  return true
end

--- Whether `value` names the folder walkthrough records are written in: a
--- non-empty string, a path relative to the folder Claude Code works in or an
--- absolute one.
---
---@param value any
---@return boolean
local function is_record_folder(value)
  return type(value) == 'string' and value ~= ''
end

--- The classes of shell commands the office tells apart, in the order they are
--- tried.
local COMMAND_CLASSES = { 'tests', 'committing', 'searching', 'reading' }

--- Whether `value` is one match of a class of commands: plain words or a glob,
--- a non-empty string; or a table of a `lua_pattern` string and nothing else.
---
---@param value any
---@return boolean
local function is_command_match(value)
  if type(value) == 'string' then
    return value ~= ''
  end
  return type(value) == 'table'
    and type(value.lua_pattern) == 'string'
    and vim.tbl_count(value) == 1
end

--- Whether `value` is the idle time of the office: a whole number of
--- milliseconds of at least 1, or `false`, which turns the office off.
---
---@param value any
---@return boolean
local function is_idle_time(value)
  return value == false or is_positive_count(value)
end

--- Whether `value` is the classes of shell commands: a table of at most the
--- four classes, each a list of matches, the Lua patterns among them read
--- whole by Lua and repeating once at most (`M.lua_pattern_problem()`).
---
--- When a Lua pattern is what is wrong, the second result says how.
---
---@param value any
---@return boolean
---@return string|nil problem
local function is_command_classes(value)
  if type(value) ~= 'table' then
    return false
  end
  for class, matches in pairs(value) do
    if
      not vim.list_contains(COMMAND_CLASSES, class)
      or not vim.islist(matches)
      or not vim.iter(matches):all(is_command_match)
    then
      return false
    end
    for _, match in ipairs(matches) do
      local problem = type(match) == 'table' and M.lua_pattern_problem(match.lua_pattern)
      if problem then
        return false, ("the Lua pattern '%s': %s"):format(match.lua_pattern, problem)
      end
    end
  end
  return true
end

--- The old name of the setting `layout.panel_numbers`, read as that setting
--- is (`aineo.entry.panel_numbers`); it is no look of the explorer.
local OLD_NAME_OF_PANEL_NUMBERS = 'explorer.numbers'

--- aineo's settings, each named by its path in `vim.g.aineo`, with its
--- default and the check its value must pass (`vim.validate`'s validator and,
--- for a function, the words that describe what it expects).
local SETTINGS = {
  {
    name = 'prefix',
    default = '\\',
    validator = is_prefix,
    expected = 'a non-empty string, or false',
  },
  {
    name = 'terminal_prefix',
    default = '<C-\\>',
    validator = is_prefix,
    expected = 'a non-empty string, or false',
  },
  { name = 'autostart', default = true, validator = 'boolean' },
  {
    name = 'claude.cmd',
    default = { 'claude' },
    validator = is_command,
    expected = 'a list of at least one string',
  },
  { name = 'claude.hide_multiplexer', default = true, validator = 'boolean' },
  {
    name = 'layout.report_height',
    default = 2 / 3,
    validator = is_share,
    expected = 'a number strictly between 0 and 1',
  },
  {
    name = 'layout.claude_side',
    default = 'left',
    validator = is_claude_side,
    expected = "'left' or 'right'",
  },
  {
    name = 'layout.orientation',
    default = 'auto',
    validator = is_orientation,
    expected = "'auto', 'horizontal' or 'vertical'",
  },
  {
    name = 'layout.explorer_column',
    default = 'right',
    validator = is_explorer_column,
    expected = "'left', 'right' or false",
  },
  {
    name = 'layout.explorer_width',
    default = 1 / 4,
    validator = is_explorer_width,
    expected = 'a whole number of at least 1 or a number strictly between 0 and 1',
  },
  { name = 'layout.file_beside_explorer', default = true, validator = 'boolean' },
  { name = 'layout.panel_numbers', default = false, validator = 'boolean' },
  { name = 'layout.claude_redraw_on_resize', default = true, validator = 'boolean' },
  {
    name = 'changes.working_branch',
    default = nil,
    validator = is_branch_name,
    expected = 'a non-empty string naming a branch',
  },
  {
    name = 'changes.graph_limit',
    default = 1000,
    validator = is_positive_count,
    expected = 'a whole number of at least 1',
  },
  {
    name = 'tabs.padding',
    default = 2,
    validator = is_padding,
    expected = 'a whole number from 0 to 8',
  },
  { name = 'tabs.always_show', default = true, validator = 'boolean' },
  {
    name = 'find.picker',
    default = 'auto',
    validator = is_find_picker,
    expected = 'one of ' .. table.concat(FIND_PICKERS, ', '),
  },
  {
    name = 'walkthrough.record_folder',
    default = 'walkthroughs',
    validator = is_record_folder,
    expected = 'a non-empty string',
  },
  { name = 'explorer.guides', default = true, validator = 'boolean' },
  { name = 'explorer.icons', default = true, validator = 'boolean' },
  { name = 'explorer.dim', default = true, validator = 'boolean' },
  { name = 'explorer.counts', default = true, validator = 'boolean' },
  { name = 'explorer.compact', default = true, validator = 'boolean' },
  { name = 'explorer.diagnostics', default = true, validator = 'boolean' },
  { name = OLD_NAME_OF_PANEL_NUMBERS, default = false, validator = 'boolean' },
  {
    name = 'office.idle_ms',
    default = 180000,
    validator = is_idle_time,
    expected = 'a whole number of at least 1, or false',
  },
  {
    name = 'office.pack',
    default = 'default',
    validator = is_office_pack,
    expected = 'a name of letters, digits, _ and -, or a list of names',
  },
  {
    name = 'office.pieces',
    default = {},
    validator = is_office_pieces,
    expected = 'a table of piece names and art files',
  },
  {
    name = 'explain.model',
    default = 'sonnet',
    validator = is_model_name,
    expected = 'a non-empty string naming a model',
  },
  {
    name = 'explain.timeout_ms',
    default = 180000,
    validator = is_positive_count,
    expected = 'a whole number of milliseconds of at least 1',
  },
  {
    name = 'explain.deep_model',
    default = 'sonnet',
    validator = is_model_name,
    expected = 'a non-empty string naming a model',
  },
  {
    name = 'explain.deep_effort',
    default = 'high',
    validator = is_effort,
    expected = 'one of ' .. table.concat(EXPLAIN_EFFORTS, ', '),
  },
  {
    name = 'explain.deep_timeout_ms',
    default = 300000,
    validator = is_positive_count,
    expected = 'a whole number of milliseconds of at least 1',
  },
  {
    name = 'explain.fix_model',
    default = 'sonnet',
    validator = is_model_name,
    expected = 'a non-empty string naming a model',
  },
  {
    name = 'explain.fix_effort',
    default = 'high',
    validator = is_effort,
    expected = 'one of ' .. table.concat(EXPLAIN_EFFORTS, ', '),
  },
  {
    name = 'explain.fix_timeout_ms',
    default = 300000,
    validator = is_positive_count,
    expected = 'a whole number of milliseconds of at least 1',
  },
  {
    name = 'explain.issues_prompt',
    default = 'Some issues were found in this code, can you check and propose a fix if the issue holds:',
    validator = is_prompt,
    expected = 'a non-empty string',
  },
  {
    name = 'write.model',
    default = 'haiku',
    validator = is_model_name,
    expected = 'a non-empty string naming a model',
  },
  {
    name = 'write.timeout_ms',
    default = 120000,
    validator = is_positive_count,
    expected = 'a whole number of milliseconds of at least 1',
  },
  {
    name = 'write.deep_model',
    default = 'sonnet',
    validator = is_model_name,
    expected = 'a non-empty string naming a model',
  },
  {
    name = 'write.deep_effort',
    default = 'high',
    validator = is_effort,
    expected = 'one of ' .. table.concat(EXPLAIN_EFFORTS, ', '),
  },
  {
    name = 'write.deep_timeout_ms',
    default = 300000,
    validator = is_positive_count,
    expected = 'a whole number of milliseconds of at least 1',
  },
  {
    name = 'office.commands',
    default = {
      tests = {
        'make test',
        'make test_file',
        'npm test',
        'pytest',
        'go test',
        'cargo test',
        'busted',
        'mix test',
        'rspec',
      },
      committing = { 'git commit', 'git push', 'gh pr create' },
      searching = { 'rg', 'grep', 'git grep', 'find', 'fd', 'ag', 'ack' },
      reading = { 'cat', 'head', 'tail', 'less', 'bat', 'sed -n' },
    },
    validator = is_command_classes,
    expected = 'a table of tests, committing, searching and reading, each a list of matches: a non-empty string, or { lua_pattern = <pattern> }',
  },
  { name = 'mcp.read_buffers', default = true, validator = 'boolean' },
}

--- The keys leading to a setting, from the outermost table inwards.
---
---@param name string a setting's name, such as `claude.cmd`
---@return string[]
local function path_of(name)
  return vim.split(name, '.', { plain = true })
end

--- The tables that group `settings`, such as `claude`, each named once, in
--- the order the settings first name them.
---
---@param settings { name: string }[]
---@return string[]
local function sections_of(settings)
  local sections, named = {}, {}
  for _, setting in ipairs(settings) do
    local path = path_of(setting.name)
    if #path > 1 and not named[path[1]] then
      named[path[1]] = true
      table.insert(sections, path[1])
    end
  end
  return sections
end

local SECTIONS = sections_of(SETTINGS)

--- Whether a full path, such as `claude.cmd`, names a setting.
local IS_SETTING = {}
for _, setting in ipairs(SETTINGS) do
  IS_SETTING[setting.name] = true
end

--- Whether a top-level key, such as `prefix`, names a setting outside any
--- section; `layout.report_height` written as one key does not.
local IS_TOP_LEVEL_SETTING = {}
for _, setting in ipairs(SETTINGS) do
  if #path_of(setting.name) == 1 then
    IS_TOP_LEVEL_SETTING[setting.name] = true
  end
end

--- Whether a top-level key, such as `claude`, names a section.
local IS_SECTION = {}
for _, section in ipairs(SECTIONS) do
  IS_SECTION[section] = true
end

--- The full paths of the keys in `source` that no setting knows — a section's
--- own keys included, as `claude.command`. Expects every section in `source`
--- to be a table.
---
---@param source table
---@return string[]
local function unknown_keys_in(source)
  local unknown = {}
  for key, value in pairs(source) do
    if IS_SECTION[key] then
      for inner_key in pairs(value) do
        local name = key .. '.' .. tostring(inner_key)
        if not IS_SETTING[name] then
          table.insert(unknown, name)
        end
      end
    elseif not IS_TOP_LEVEL_SETTING[key] then
      table.insert(unknown, tostring(key))
    end
  end
  return unknown
end

--- The full paths of the keys no setting knows across `sources`, each named
--- once, in sorted order.
---
---@param sources table[]
---@return string[]
local function unknown_keys_across(sources)
  local named = {}
  for _, source in ipairs(sources) do
    for _, key in ipairs(unknown_keys_in(source)) do
      named[key] = true
    end
  end
  local unknown = vim.tbl_keys(named)
  table.sort(unknown)
  return unknown
end

--- The value `source` holds for the setting named `name`, if any.
---
---@param source table
---@param name string
---@return any
local function value_in(source, name)
  return vim.tbl_get(source, unpack(path_of(name)))
end

--- Checks every value `source` gives: the source itself and each section must
--- be tables, and each setting must pass its check. `false` counts as given.
--- Raises an error naming the offending value's full path.
---
---@param source_name string how an error names the source itself
---@param source any
local function check_source(source_name, source)
  vim.validate(source_name, source, 'table', true)
  if source == nil then
    return
  end
  for _, section in ipairs(SECTIONS) do
    vim.validate(section, source[section], 'table', true)
  end
  for _, setting in ipairs(SETTINGS) do
    vim.validate(
      setting.name,
      value_in(source, setting.name),
      setting.validator,
      true,
      setting.expected
    )
  end
end

--- Puts `value` into `config` at the setting named `name`, creating the
--- enclosing tables it needs.
---
---@param config table
---@param name string
---@param value any
local function put(config, name, value)
  local path = path_of(name)
  local parent = config
  for depth = 1, #path - 1 do
    parent[path[depth]] = parent[path[depth]] or {}
    parent = parent[path[depth]]
  end
  parent[path[#path]] = value
end

--- The value of `setting` from the first of `sources` that gives one — `false`
--- included — or its default when none does.
---
---@param setting { name: string, default: any }
---@param sources table[] the sources, the one that wins first
---@return any
local function resolve_setting(setting, sources)
  for _, source in ipairs(sources) do
    local value = value_in(source, setting.name)
    if value ~= nil then
      return value
    end
  end
  return setting.default
end

--- A plain copy of `value`, sharing nothing with it: every table is copied at
--- every depth, keys and values alike, and no copy carries a metatable — so a
--- copied table holds its own keys and values only, as `vim.g.aineo` would.
--- A table reached twice, but not from inside itself, is copied twice.
---
--- Raises an error naming `opts`, as `require('aineo').setup()` calls the
--- options, when a table contains itself, at any depth, as a key or a value.
---
---@param value any
---@param enclosing? table<table, true> the tables `value` was reached from
---@return any
local function plain_copy(value, enclosing)
  if type(value) ~= 'table' then
    return value
  end
  enclosing = enclosing or {}
  if enclosing[value] then
    error('opts: contains itself', 0)
  end
  enclosing[value] = true
  local copy = {}
  for key, inner_value in pairs(value) do
    copy[plain_copy(key, enclosing)] = plain_copy(inner_value, enclosing)
  end
  enclosing[value] = nil
  return copy
end

--- Records a plain copy of the options `require('aineo').setup()` was given —
--- their own keys and values, never what a metatable reaches — replacing
--- whatever was recorded before. Counterpart of `recorded_setup_options()`.
---
--- Raises an error naming `opts` when `setup_options` contain themselves, and
--- keeps the record it held then.
---
---@param setup_options table
function M.record_setup_options(setup_options)
  recorded_setup_options = plain_copy(setup_options)
end

--- A copy of the options `require('aineo').setup()` recorded last; an empty
--- table until it is called. Like the record, it carries no metatable, and
--- editing it changes no record.
---
---@return table
function M.recorded_setup_options()
  return vim.deepcopy(recorded_setup_options)
end

--- Resolves aineo's configuration from its two sources: each setting comes from
--- the `setup()` options, else from `vim.g.aineo`, else from its default —
--- `false` counts as given. The result shares no table with the sources or the
--- defaults.
---
--- Raises an error naming the full path of the first wrong value either source
--- gives — `claude.cmd`, never `cmd` — even when the other source overrides it.
--- A key no setting knows is no error: it is returned.
---
---@param global_settings? table the value of `vim.g.aineo`
---@param setup_options? table the options `require('aineo').setup()` recorded
---@return table config every setting, shaped as `vim.g.aineo`
---@return string[] unknown_keys the full paths of the keys no setting knows, each once, sorted
function M.resolve_config(global_settings, setup_options)
  check_source('vim.g.aineo', global_settings)
  check_source('setup_options', setup_options)
  local sources = { setup_options or {}, global_settings or {} }
  local config = {}
  for _, setting in ipairs(SETTINGS) do
    put(config, setting.name, vim.deepcopy(resolve_setting(setting, sources)))
  end
  return config, unknown_keys_across(sources)
end

--- The value of the setting `setting` in `source`, or why it is wrong: its
--- section is no table, or its value fails the setting's validator.
---
---@param source table
---@param setting table
---@return any value nil when the source gives none, or gives a wrong one
---@return string|nil problem
local function checked_value_in(source, setting)
  local section = setting.name:match('^(%w+)%.')
  if section and source[section] ~= nil and type(source[section]) ~= 'table' then
    return nil, ('%s: expected table, got %s'):format(section, type(source[section]))
  end
  local value = value_in(source, setting.name)
  local valid, problem =
    pcall(vim.validate, setting.name, value, setting.validator, true, setting.expected)
  if not valid then
    return nil, (tostring(problem):gsub('^.-:%d+: ', ''))
  end
  return value, nil
end

--- The looks of the explorer (`explorer.*`) as `resolve_config()` takes them
--- from the two sources, but without raising: a look whose value is wrong
--- has its default, and a problem names it; a setting elsewhere that is wrong
--- changes nothing here. A source that is no table is a problem too, and gives
--- no look.
---
---@param global_settings? table the value of `vim.g.aineo`
---@param setup_options? table the options `require('aineo').setup()` recorded
---@return table<string, boolean> looks each look of the explorer, by name
---@return string[] problems one line for each source that is no table, then for each wrong value, in the order of the looks
function M.explorer_looks(global_settings, setup_options)
  local looks, problems = {}, {}
  local sources = {}
  for _, named in ipairs({
    { name = 'setup_options', value = setup_options },
    { name = 'vim.g.aineo', value = global_settings },
  }) do
    if type(named.value) == 'table' then
      table.insert(sources, named.value)
    elseif named.value ~= nil then
      table.insert(problems, ('%s: expected table, got %s'):format(named.name, type(named.value)))
    end
  end
  for _, setting in ipairs(SETTINGS) do
    if vim.startswith(setting.name, 'explorer.') and setting.name ~= OLD_NAME_OF_PANEL_NUMBERS then
      local chosen, wrong = setting.default, nil
      for _, source in ipairs(sources) do
        local value, problem = checked_value_in(source, setting)
        wrong = wrong or problem
        if value ~= nil then
          chosen = value
          break
        end
      end
      looks[setting.name:sub(#'explorer.' + 1)] = chosen
      if wrong then
        table.insert(problems, wrong)
      end
    end
  end
  return looks, problems
end

return M
