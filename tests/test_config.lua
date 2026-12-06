local MiniTest = require('mini.test')
local config = require('aineo.config')
local office_host = dofile('tests/helpers/office_host.lua')

local eq = MiniTest.expect.equality
local expect = MiniTest.expect

local DEFAULTS = {
  prefix = '\\',
  terminal_prefix = '<C-\\>',
  autostart = true,
  claude = { cmd = { 'claude' }, hide_multiplexer = true },
  layout = {
    report_height = 2 / 3,
    claude_side = 'left',
    orientation = 'auto',
    explorer_column = 'right',
    explorer_width = 1 / 4,
    file_beside_explorer = true,
    panel_numbers = false,
    claude_redraw_on_resize = true,
  },
  changes = { graph_limit = 1000 },
  tabs = { padding = 2, always_show = true },
  find = { picker = 'auto' },
  walkthrough = { record_folder = 'walkthroughs' },
  explorer = {
    guides = true,
    icons = true,
    dim = true,
    counts = true,
    compact = true,
    diagnostics = true,
    numbers = false,
  },
  explain = {
    model = 'sonnet',
    timeout_ms = 180000,
    deep_model = 'sonnet',
    deep_effort = 'high',
    deep_timeout_ms = 300000,
    fix_model = 'sonnet',
    fix_effort = 'high',
    fix_timeout_ms = 300000,
    issues_prompt = 'Some issues were found in this code, can you check and propose a fix if the issue holds:',
  },
  write = {
    model = 'haiku',
    timeout_ms = 120000,
    deep_model = 'sonnet',
    deep_effort = 'high',
    deep_timeout_ms = 300000,
  },
  office = {
    idle_ms = 180000,
    pack = 'default',
    pieces = {},
    commands = {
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
  },
  mcp = { read_buffers = true },
}

--- The office's settings, as the office entry module gives them.
local OFFICE_SETTINGS = require('aineo.office_plugin').settings(office_host.host())

--- aineo's configuration resolved from `global_settings` and `setup_options`
--- with the office's settings (`aineo.config`'s `resolve_config()`).
---
---@param global_settings? table
---@param setup_options? table
---@return table config
---@return string[] unknown_keys
local function resolve_config(global_settings, setup_options)
  return config.resolve_config(global_settings, setup_options, OFFICE_SETTINGS)
end

local T = MiniTest.new_set()

T['resolve_config()'] = MiniTest.new_set()

T['resolve_config()']['returns the defaults, and no unknown key, when nothing is set'] = function()
  local resolved, unknown_keys = resolve_config(nil, nil)

  eq(resolved, DEFAULTS)
  eq(unknown_keys, {})
end

T['resolve_config()']['takes a setting from vim.g.aineo over its default'] = function()
  local resolved = resolve_config({ prefix = ',', layout = { report_height = 0.5 } }, nil)

  eq(
    resolved,
    vim.tbl_deep_extend('force', DEFAULTS, {
      prefix = ',',
      layout = { report_height = 0.5 },
    })
  )
end

T['resolve_config()']['takes a setting from setup() over vim.g.aineo'] = function()
  local resolved = resolve_config({ prefix = ',' }, { prefix = ';' })

  eq(resolved.prefix, ';')
end

T['resolve_config()']['merges the two sources setting by setting'] = function()
  local resolved = resolve_config(
    { layout = { report_height = 0.5 } },
    { claude = { cmd = { 'my-claude', '--verbose' } } }
  )

  eq(
    resolved,
    vim.tbl_deep_extend('force', DEFAULTS, {
      claude = { cmd = { 'my-claude', '--verbose' } },
      layout = { report_height = 0.5 },
    })
  )
end

T['resolve_config()']['keeps false as a setting, never replacing it with the default'] =
  MiniTest.new_set({
    parametrize = { { 'prefix' }, { 'terminal_prefix' }, { 'autostart' } },
  })

T['resolve_config()']['keeps false as a setting, never replacing it with the default']['from setup()'] = function(
  key
)
  local resolved = resolve_config({}, { [key] = false })

  eq(resolved[key], false)
end

T['resolve_config()']['keeps claude.hide_multiplexer false, never replacing it with the default'] = function()
  local from_setup = resolve_config({}, { claude = { hide_multiplexer = false } })
  local from_global = resolve_config({ claude = { hide_multiplexer = false } }, nil)

  eq({ from_setup.claude.hide_multiplexer, from_global.claude.hide_multiplexer }, { false, false })
end

T['resolve_config()']['refuses a wrong value, naming its full path'] = MiniTest.new_set({
  parametrize = {
    { { global = { prefix = true }, refusal = 'prefix: expected' } },
    { { global = { prefix = 1 }, refusal = 'prefix: expected' } },
    { { global = { terminal_prefix = true }, refusal = 'terminal_prefix: expected' } },
    { { global = { terminal_prefix = 1 }, refusal = 'terminal_prefix: expected' } },
    { { global = { autostart = 'yes' }, refusal = 'autostart: expected' } },
    { { global = { claude = { cmd = 'claude' } }, refusal = 'claude%.cmd: expected' } },
    {
      {
        global = { claude = { hide_multiplexer = 'yes' } },
        refusal = 'claude%.hide_multiplexer: expected',
      },
    },
    {
      {
        setup = { claude = { hide_multiplexer = 1 } },
        refusal = 'claude%.hide_multiplexer: expected',
      },
    },
    { { global = { claude = { cmd = {} } }, refusal = 'claude%.cmd: expected' } },
    { { global = { claude = { cmd = { 'claude', 1 } } }, refusal = 'claude%.cmd: expected' } },
    {
      {
        global = { layout = { report_height = '2/3' } },
        refusal = 'layout%.report_height: expected',
      },
    },
    {
      {
        global = { changes = { working_branch = '' } },
        refusal = 'changes%.working_branch: expected',
      },
    },
    {
      {
        global = { changes = { working_branch = false } },
        refusal = 'changes%.working_branch: expected',
      },
    },
    {
      {
        global = { changes = { working_branch = 1 } },
        refusal = 'changes%.working_branch: expected',
      },
    },
    {
      {
        global = { changes = { working_branch = { 'origin/dev' } } },
        refusal = 'changes%.working_branch: expected',
      },
    },
    {
      {
        setup = { changes = { working_branch = '' } },
        refusal = 'changes%.working_branch: expected',
      },
    },
    { { global = { changes = 'origin/dev' }, refusal = 'changes: expected' } },
    { { global = { claude = 'claude' }, refusal = 'claude: expected' } },
    { { global = { layout = 0.5 }, refusal = 'layout: expected' } },
    { { global = 'aineo', refusal = 'vim%.g%.aineo: expected' } },
    { { setup = 1, refusal = 'setup_options: expected' } },
    { { setup = { autostart = 'yes' }, refusal = 'autostart: expected' } },
    { { global = { prefix = 1 }, setup = { prefix = ',' }, refusal = 'prefix: expected' } },
  },
})

T['resolve_config()']['refuses a wrong value, naming its full path']['from either source'] = function(
  case
)
  expect.error(function()
    resolve_config(case.global, case.setup)
  end, case.refusal)
end

T['resolve_config()']['refuses an empty prefix, which would map the keys it prefixes themselves'] = function()
  expect.error(function()
    resolve_config({ prefix = '' }, nil)
  end, 'prefix: expected a non%-empty string, or false')
end

T['resolve_config()']['refuses an empty terminal prefix, which would map the keys it prefixes themselves'] = function()
  expect.error(function()
    resolve_config({ terminal_prefix = '' }, nil)
  end, 'terminal_prefix: expected a non%-empty string, or false')
end

T['resolve_config()']['refuses a report height not strictly between 0 and 1'] = MiniTest.new_set({
  parametrize = { { 0 }, { 1 }, { 1.5 }, { -0.25 } },
})

T['resolve_config()']['refuses a report height not strictly between 0 and 1']['as layout.report_height'] = function(
  height
)
  expect.error(function()
    resolve_config({ layout = { report_height = height } }, nil)
  end, 'layout%.report_height: expected')
end

T['resolve_config()']['takes the side Claude Code is on from either source, the left by default'] = function()
  local from_global = resolve_config({ layout = { claude_side = 'right' } }, nil)
  local from_setup = resolve_config(nil, { layout = { claude_side = 'right' } })

  eq(from_global.layout.claude_side, 'right')
  eq(from_setup.layout.claude_side, 'right')
  eq(resolve_config(nil, nil).layout.claude_side, 'left')
end

T['resolve_config()']['refuses a side for Claude Code that is not left or right'] =
  MiniTest.new_set({
    parametrize = { { 'middle' }, { '' }, { 'Left' }, { false }, { 1 }, { {} } },
  })

T['resolve_config()']['refuses a side for Claude Code that is not left or right']['as layout.claude_side'] = function(
  side
)
  expect.error(function()
    resolve_config({ layout = { claude_side = side } }, nil)
  end, "layout%.claude_side: expected 'left' or 'right'")
end

T['resolve_config()']['takes how the layout lies from either source, auto by default'] = function()
  local from_global = resolve_config({ layout = { orientation = 'vertical' } }, nil)
  local from_setup = resolve_config(nil, { layout = { orientation = 'horizontal' } })

  eq(from_global.layout.orientation, 'vertical')
  eq(from_setup.layout.orientation, 'horizontal')
  eq(resolve_config(nil, nil).layout.orientation, 'auto')
end

T['resolve_config()']['refuses an orientation that is not auto, horizontal or vertical'] =
  MiniTest.new_set({
    parametrize = { { 'portrait' }, { '' }, { 'Vertical' }, { true }, { 1 }, { {} } },
  })

T['resolve_config()']['refuses an orientation that is not auto, horizontal or vertical']['as layout.orientation'] = function(
  orientation
)
  expect.error(function()
    resolve_config({ layout = { orientation = orientation } }, nil)
  end, "layout%.orientation: expected 'auto', 'horizontal' or 'vertical'")
end

T['resolve_config()']['takes the side of the explorer column from either source, the right by default'] = function()
  local from_global = resolve_config({ layout = { explorer_column = 'left' } }, nil)
  local from_setup = resolve_config(nil, { layout = { explorer_column = 'right' } })

  eq(from_global.layout.explorer_column, 'left')
  eq(from_setup.layout.explorer_column, 'right')
  eq(resolve_config(nil, nil).layout.explorer_column, 'right')
  eq(resolve_config({ layout = { explorer_column = false } }, nil).layout.explorer_column, false)
end

T['resolve_config()']['refuses an explorer column that is not left, right or false'] =
  MiniTest.new_set({
    parametrize = { { 'middle' }, { '' }, { 'Left' }, { true }, { 1 }, { {} } },
  })

T['resolve_config()']['refuses an explorer column that is not left, right or false']['as layout.explorer_column'] = function(
  column
)
  expect.error(function()
    resolve_config({ layout = { explorer_column = column } }, nil)
  end, "layout%.explorer_column: expected 'left', 'right' or false")
end

T['resolve_config()']['takes the width of the explorer column from either source, a quarter of the screen by default'] = function()
  local from_global = resolve_config({ layout = { explorer_width = 40 } }, nil)
  local from_setup = resolve_config(nil, { layout = { explorer_width = 12 } })

  eq(from_global.layout.explorer_width, 40)
  eq(from_setup.layout.explorer_width, 12)
  eq(resolve_config(nil, nil).layout.explorer_width, 1 / 4)
end

T['resolve_config()']['takes an explorer width that is a share of the screen'] = MiniTest.new_set({
  parametrize = { { 1 / 3 }, { 0.5 }, { 0.01 }, { 0.99 } },
})

T['resolve_config()']['takes an explorer width that is a share of the screen']['as layout.explorer_width'] = function(
  share
)
  local resolved = resolve_config({ layout = { explorer_width = share } }, nil)

  eq(resolved.layout.explorer_width, share)
end

T['resolve_config()']['takes an explorer width of 1 as one column, not the whole screen'] = function()
  local resolved = resolve_config(nil, { layout = { explorer_width = 1 } })

  eq(resolved.layout.explorer_width, 1)
end

T['resolve_config()']['refuses an explorer width that is neither a whole number from 1 nor a share'] =
  MiniTest.new_set({
    parametrize = {
      { 0 },
      { -3 },
      { -0.2 },
      { 1.5 },
      { 40.5 },
      { '30' },
      { true },
      { math.huge },
    },
  })

T['resolve_config()']['refuses an explorer width that is neither a whole number from 1 nor a share']['as layout.explorer_width'] = function(
  width
)
  expect.error(
    function()
      resolve_config({ layout = { explorer_width = width } }, nil)
    end,
    'layout%.explorer_width: expected a whole number of at least 1 or a number strictly between 0 and 1'
  )
end

T['resolve_config()']['keeps layout.file_beside_explorer false from either source, true by default'] = function()
  local from_global = resolve_config({ layout = { file_beside_explorer = false } }, nil)
  local from_setup = resolve_config(nil, { layout = { file_beside_explorer = false } })

  eq(
    { from_global.layout.file_beside_explorer, from_setup.layout.file_beside_explorer },
    { false, false }
  )
  eq(resolve_config(nil, nil).layout.file_beside_explorer, true)
end

T['resolve_config()']['refuses a file_beside_explorer that is not a boolean'] = MiniTest.new_set({
  parametrize = { { 'left' }, { 'yes' }, { 1 }, { {} } },
})

T['resolve_config()']['refuses a file_beside_explorer that is not a boolean']['as layout.file_beside_explorer'] = function(
  value
)
  expect.error(function()
    resolve_config({ layout = { file_beside_explorer = value } }, nil)
  end, 'layout%.file_beside_explorer: expected boolean')
end

T['resolve_config()']['keeps mcp.read_buffers false from either source, true by default'] = function()
  local from_global = resolve_config({ mcp = { read_buffers = false } }, nil)
  local from_setup = resolve_config(nil, { mcp = { read_buffers = false } })

  eq({ from_global.mcp.read_buffers, from_setup.mcp.read_buffers }, { false, false })
  eq(resolve_config(nil, nil).mcp.read_buffers, true)
end

T['resolve_config()']['refuses an mcp.read_buffers that is not a boolean'] = MiniTest.new_set({
  parametrize = { { 'no' }, { 0 }, { {} } },
})

T['resolve_config()']['refuses an mcp.read_buffers that is not a boolean']['as mcp.read_buffers'] = function(
  value
)
  expect.error(function()
    resolve_config({ mcp = { read_buffers = value } }, nil)
  end, 'mcp%.read_buffers: expected boolean')
end

T['resolve_config()']['takes layout.panel_numbers from either source, off by default'] = function()
  local from_global = resolve_config({ layout = { panel_numbers = true } }, nil)
  local from_setup = resolve_config(nil, { layout = { panel_numbers = true } })

  eq({ from_global.layout.panel_numbers, from_setup.layout.panel_numbers }, { true, true })
  eq(resolve_config(nil, nil).layout.panel_numbers, false)
end

T['resolve_config()']['refuses a panel_numbers that is not a boolean'] = MiniTest.new_set({
  parametrize = { { 'left' }, { 'yes' }, { 1 }, { {} } },
})

T['resolve_config()']['refuses a panel_numbers that is not a boolean']['as layout.panel_numbers'] = function(
  value
)
  expect.error(function()
    resolve_config({ layout = { panel_numbers = value } }, nil)
  end, 'layout%.panel_numbers: expected boolean')
end

T['resolve_config()']['takes layout.claude_redraw_on_resize from either source, on by default'] = function()
  local from_global = resolve_config({ layout = { claude_redraw_on_resize = false } }, nil)
  local from_setup = resolve_config(nil, { layout = { claude_redraw_on_resize = false } })

  eq(
    { from_global.layout.claude_redraw_on_resize, from_setup.layout.claude_redraw_on_resize },
    { false, false }
  )
  eq(resolve_config(nil, nil).layout.claude_redraw_on_resize, true)
end

T['resolve_config()']['refuses a claude_redraw_on_resize that is not a boolean'] =
  MiniTest.new_set({
    parametrize = { { 'left' }, { 'yes' }, { 1 }, { {} } },
  })

T['resolve_config()']['refuses a claude_redraw_on_resize that is not a boolean']['as layout.claude_redraw_on_resize'] = function(
  value
)
  expect.error(function()
    resolve_config({ layout = { claude_redraw_on_resize = value } }, nil)
  end, 'layout%.claude_redraw_on_resize: expected boolean')
end

T['resolve_config()']['takes the padding of the tab titles from either source, 2 by default'] = function()
  local from_global = resolve_config({ tabs = { padding = 0 } }, nil)
  local from_setup = resolve_config({ tabs = { padding = 0 } }, { tabs = { padding = 4 } })
  local widest = resolve_config({ tabs = { padding = 8 } }, nil)

  eq(from_global.tabs.padding, 0)
  eq(from_setup.tabs.padding, 4)
  eq(widest.tabs.padding, 8)
  eq(resolve_config(nil, nil).tabs.padding, 2)
end

T['resolve_config()']['refuses a padding that is not a whole number from 0 to 8'] =
  MiniTest.new_set({
    parametrize = { { -1 }, { 1.5 }, { '2' }, { false }, { 9 }, { math.huge } },
  })

T['resolve_config()']['refuses a padding that is not a whole number from 0 to 8']['as tabs.padding'] = function(
  padding
)
  expect.error(function()
    resolve_config({ tabs = { padding = padding } }, nil)
  end, 'tabs%.padding: expected a whole number from 0 to 8')
end

local EXPLORER_LOOKS = { 'guides', 'icons', 'dim', 'counts', 'compact', 'diagnostics' }

T['resolve_config()']['takes each look of the explorer from either source, on by default'] = function()
  for _, look in ipairs(EXPLORER_LOOKS) do
    local from_global = resolve_config({ explorer = { [look] = false } }, nil)
    local from_setup = resolve_config(
      { explorer = { [look] = false } },
      { explorer = { [look] = true } }
    )

    eq(from_global.explorer[look], false)
    eq(from_setup.explorer[look], true)
    eq(resolve_config(nil, nil).explorer[look], true)
  end
end

T['resolve_config()']['turns off one look of the explorer and keeps the others'] = function()
  local resolved = resolve_config(nil, { explorer = { icons = false } })

  eq(resolved.explorer, {
    guides = true,
    icons = false,
    dim = true,
    counts = true,
    compact = true,
    diagnostics = true,
    numbers = false,
  })
end

T['resolve_config()']['takes explorer.numbers from either source, off by default'] = function()
  local from_global = resolve_config({ explorer = { numbers = true } }, nil)
  local from_setup = resolve_config(
    { explorer = { numbers = true } },
    { explorer = { numbers = false } }
  )

  eq({ from_global.explorer.numbers, from_setup.explorer.numbers }, { true, false })
  eq(resolve_config(nil, nil).explorer.numbers, false)
end

T['resolve_config()']['refuses a look of the explorer that is not a boolean'] = MiniTest.new_set({
  parametrize = {
    { 'guides' },
    { 'icons' },
    { 'dim' },
    { 'counts' },
    { 'compact' },
    { 'diagnostics' },
    { 'numbers' },
  },
})

T['resolve_config()']['refuses a look of the explorer that is not a boolean']['as explorer.<look>'] = function(
  look
)
  expect.error(function()
    resolve_config({ explorer = { [look] = 'no' } }, nil)
  end, 'explorer%.' .. look .. ': expected boolean')
end

--- The defaults of the looks of the explorer: its settings but `numbers`, the
--- old name of `layout.panel_numbers`, which is no look.
local LOOK_DEFAULTS = vim.deepcopy(DEFAULTS.explorer)
LOOK_DEFAULTS.numbers = nil

T['explorer_looks()'] = MiniTest.new_set()

T['explorer_looks()']['are the looks resolve_config() gives, with no problem, when every value is right'] = function()
  local looks, problems = config.explorer_looks(
    { explorer = { dim = false } },
    { explorer = { icons = false } }
  )

  eq(looks, {
    guides = true,
    icons = false,
    dim = false,
    counts = true,
    compact = true,
    diagnostics = true,
  })
  eq(problems, {})
end

T['explorer_looks()']['keep the default of a look whose value is wrong, and say which, the others as given'] = function()
  local looks, problems =
    config.explorer_looks({ explorer = { guides = 'no', icons = false } }, nil)

  eq(looks.guides, true)
  eq(looks.icons, false)
  eq(#problems, 1)
  expect.no_equality(problems[1]:find('explorer.guides', 1, true), nil)
end

T['explorer_looks()']['keep every default when the explorer section is no table, saying so once for each look'] = function()
  local looks, problems = config.explorer_looks({ explorer = 'no' }, nil)

  eq(looks, LOOK_DEFAULTS)
  eq(#problems, 6)
end

T['explorer_looks()']['keep every default, telling so, for a source that is no table'] =
  MiniTest.new_set({
    parametrize = { { 5 }, { 'text' }, { true } },
  })

T['explorer_looks()']['keep every default, telling so, for a source that is no table']['as either source'] = function(
  source
)
  local from_global, global_problems = config.explorer_looks(source, nil)
  local from_setup, setup_problems = config.explorer_looks(nil, source)

  eq(from_global, LOOK_DEFAULTS)
  eq(from_setup, LOOK_DEFAULTS)
  eq(#global_problems, 1)
  eq(#setup_problems, 1)
  expect.no_equality(global_problems[1]:find('vim.g.aineo', 1, true), nil)
  expect.no_equality(setup_problems[1]:find('setup_options', 1, true), nil)
end

T['explorer_looks()']['take the looks of the source that is a table when the other is not'] = function()
  local looks, problems = config.explorer_looks(5, { explorer = { dim = false } })

  eq(looks.dim, false)
  eq(#problems, 1)
end

T['explorer_looks()']['ignore a setting that is wrong elsewhere'] = function()
  local looks, problems = config.explorer_looks({ tabs = { padding = 'wide' } }, nil)

  eq(looks, LOOK_DEFAULTS)
  eq(problems, {})
end

T['resolve_config()']['takes whether the tab line always shows from either source, true by default'] = function()
  local from_global = resolve_config({ tabs = { always_show = false } }, nil)
  local from_setup = resolve_config(
    { tabs = { always_show = false } },
    { tabs = { always_show = true } }
  )

  eq(from_global.tabs.always_show, false)
  eq(from_setup.tabs.always_show, true)
  eq(resolve_config(nil, nil).tabs.always_show, true)
end

T['resolve_config()']['refuses an always_show that is not a boolean'] = MiniTest.new_set({
  parametrize = { { 1 }, { 'true' }, { {} } },
})

T['resolve_config()']['refuses an always_show that is not a boolean']['as tabs.always_show'] = function(
  always_show
)
  expect.error(function()
    resolve_config({ tabs = { always_show = always_show } }, nil)
  end, 'tabs%.always_show: expected boolean')
end

T['resolve_config()']['takes the picker of the file finder from either source, auto by default'] = function()
  local from_global = resolve_config({ find = { picker = 'telescope' } }, nil)
  local from_setup = resolve_config(
    { find = { picker = 'telescope' } },
    { find = { picker = 'fzf-lua' } }
  )

  eq(from_global.find.picker, 'telescope')
  eq(from_setup.find.picker, 'fzf-lua')
  eq(resolve_config(nil, nil).find.picker, 'auto')
end

T['resolve_config()']['takes each picker the file finder knows'] = MiniTest.new_set({
  parametrize = { { 'auto' }, { 'snacks' }, { 'fzf-lua' }, { 'telescope' }, { 'mini.pick' } },
})

T['resolve_config()']['takes each picker the file finder knows']['as find.picker'] = function(
  picker
)
  eq(resolve_config({ find = { picker = picker } }, nil).find.picker, picker)
end

T['resolve_config()']['refuses a picker the file finder does not know'] = MiniTest.new_set({
  parametrize = { { 'ctrlp' }, { '' }, { false }, { 1 }, { {} } },
})

T['resolve_config()']['refuses a picker the file finder does not know']['as find.picker'] = function(
  picker
)
  expect.error(function()
    resolve_config({ find = { picker = picker } }, nil)
  end, 'find%.picker: expected one of auto, snacks, fzf%-lua, telescope, mini%.pick')
end

T['resolve_config()']['takes the folder of the walkthrough records from either source, walkthroughs by default'] = function()
  local from_global = resolve_config({ walkthrough = { record_folder = 'records' } }, nil)
  local from_setup = resolve_config(
    { walkthrough = { record_folder = 'records' } },
    { walkthrough = { record_folder = '/srv/records' } }
  )

  eq(from_global.walkthrough.record_folder, 'records')
  eq(from_setup.walkthrough.record_folder, '/srv/records')
  eq(resolve_config(nil, nil).walkthrough.record_folder, 'walkthroughs')
end

T['resolve_config()']['refuses a record folder that is not a non-empty string'] = MiniTest.new_set({
  parametrize = { { '' }, { false }, { 1 }, { {} } },
})

T['resolve_config()']['refuses a record folder that is not a non-empty string']['as walkthrough.record_folder'] = function(
  folder
)
  expect.error(function()
    resolve_config({ walkthrough = { record_folder = folder } }, nil)
  end, 'walkthrough%.record_folder: expected a non%-empty string')
end

T['resolve_config()']['takes the working branch of the changes pane from either source, none by default'] = function()
  local from_global = resolve_config({ changes = { working_branch = 'origin/dev' } }, nil)
  local from_setup = resolve_config(
    { changes = { working_branch = 'origin/dev' } },
    { changes = { working_branch = 'dev' } }
  )

  eq(from_global.changes, { working_branch = 'origin/dev', graph_limit = 1000 })
  eq(from_setup.changes, { working_branch = 'dev', graph_limit = 1000 })
  eq(resolve_config(nil, nil).changes.working_branch, nil)
end

T['resolve_config()']['takes the commit graph’s limit from either source, 1000 by default'] = function()
  local from_global = resolve_config({ changes = { graph_limit = 50 } }, nil)
  local from_setup = resolve_config(
    { changes = { graph_limit = 50 } },
    { changes = { graph_limit = 1 } }
  )

  eq(from_global.changes.graph_limit, 50)
  eq(from_setup.changes.graph_limit, 1)
  eq(resolve_config(nil, nil).changes.graph_limit, 1000)
end

T['resolve_config()']['refuses a graph limit that is not a whole number of at least 1'] =
  MiniTest.new_set({
    parametrize = { { 0 }, { -5 }, { 2.5 }, { '100' }, { false }, { math.huge } },
  })

T['resolve_config()']['refuses a graph limit that is not a whole number of at least 1']['as changes.graph_limit'] = function(
  limit
)
  expect.error(function()
    resolve_config({ changes = { graph_limit = limit } }, nil)
  end, 'changes%.graph_limit: expected a whole number of at least 1')
end

T['resolve_config()']['takes the model that explains code from either source, sonnet by default'] = function()
  local from_global = resolve_config({ explain = { model = 'opus' } }, nil)
  local from_setup = resolve_config(
    { explain = { model = 'opus' } },
    { explain = { model = 'haiku' } }
  )

  eq(from_global.explain.model, 'opus')
  eq(from_setup.explain.model, 'haiku')
  eq(resolve_config(nil, nil).explain.model, 'sonnet')
end

T['resolve_config()']['refuses a model that is not a non-empty string'] = MiniTest.new_set({
  parametrize = { { '' }, { 5 }, { false }, { { 'sonnet' } } },
})

T['resolve_config()']['refuses a model that is not a non-empty string']['as explain.model'] = function(
  model
)
  expect.error(function()
    resolve_config({ explain = { model = model } }, nil)
  end, 'explain%.model: expected a non%-empty string naming a model')
end

T['resolve_config()']['takes how long code is explained at most from either source, 180000 ms by default'] = function()
  local from_global = resolve_config({ explain = { timeout_ms = 1000 } }, nil)
  local from_setup = resolve_config(
    { explain = { timeout_ms = 1000 } },
    { explain = { timeout_ms = 1 } }
  )

  eq(from_global.explain.timeout_ms, 1000)
  eq(from_setup.explain.timeout_ms, 1)
  eq(resolve_config(nil, nil).explain.timeout_ms, 180000)
end

T['resolve_config()']['refuses a timeout that is not a whole number of milliseconds of at least 1'] =
  MiniTest.new_set({
    parametrize = { { 0 }, { -5 }, { 2.5 }, { '100' }, { false }, { math.huge } },
  })

T['resolve_config()']['refuses a timeout that is not a whole number of milliseconds of at least 1']['as explain.timeout_ms'] = function(
  timeout
)
  expect.error(function()
    resolve_config({ explain = { timeout_ms = timeout } }, nil)
  end, 'explain%.timeout_ms: expected a whole number of milliseconds of at least 1')
end

T['resolve_config()']['takes the deep explanation settings from either source: Sonnet, effort high and 300000 ms by default'] = function()
  local from_global = resolve_config(
    { explain = { deep_model = 'opus', deep_effort = 'max', deep_timeout_ms = 1000 } },
    nil
  )
  local from_setup = resolve_config(
    { explain = { deep_model = 'opus', deep_effort = 'max', deep_timeout_ms = 1000 } },
    { explain = { deep_model = 'haiku', deep_effort = 'low', deep_timeout_ms = 1 } }
  )
  local defaults = resolve_config(nil, nil).explain

  eq({
    from_global.explain.deep_model,
    from_global.explain.deep_effort,
    from_global.explain.deep_timeout_ms,
  }, { 'opus', 'max', 1000 })
  eq({
    from_setup.explain.deep_model,
    from_setup.explain.deep_effort,
    from_setup.explain.deep_timeout_ms,
  }, { 'haiku', 'low', 1 })
  eq(
    { defaults.deep_model, defaults.deep_effort, defaults.deep_timeout_ms },
    { 'sonnet', 'high', 300000 }
  )
end

T['resolve_config()']['refuses a deep model that is not a non-empty string'] = MiniTest.new_set({
  parametrize = { { '' }, { 5 }, { false }, { { 'sonnet' } } },
})

T['resolve_config()']['refuses a deep model that is not a non-empty string']['as explain.deep_model'] = function(
  model
)
  expect.error(function()
    resolve_config({ explain = { deep_model = model } }, nil)
  end, 'explain%.deep_model: expected a non%-empty string naming a model')
end

T['resolve_config()']['refuses a deep effort that is not low, medium, high, xhigh or max'] =
  MiniTest.new_set({
    parametrize = { { '' }, { 'highest' }, { 'High' }, { 5 }, { false } },
  })

T['resolve_config()']['refuses a deep effort that is not low, medium, high, xhigh or max']['as explain.deep_effort'] = function(
  effort
)
  expect.error(function()
    resolve_config({ explain = { deep_effort = effort } }, nil)
  end, 'explain%.deep_effort: expected one of low, medium, high, xhigh, max')
end

T['resolve_config()']['takes each of the five deep efforts'] = MiniTest.new_set({
  parametrize = { { 'low' }, { 'medium' }, { 'high' }, { 'xhigh' }, { 'max' } },
})

T['resolve_config()']['takes each of the five deep efforts']['as explain.deep_effort'] = function(
  effort
)
  eq(resolve_config({ explain = { deep_effort = effort } }, nil).explain.deep_effort, effort)
end

T['resolve_config()']['refuses a deep timeout that is not a whole number of milliseconds of at least 1'] =
  MiniTest.new_set({
    parametrize = { { 0 }, { -5 }, { 2.5 }, { '100' }, { false }, { math.huge } },
  })

T['resolve_config()']['refuses a deep timeout that is not a whole number of milliseconds of at least 1']['as explain.deep_timeout_ms'] = function(
  timeout
)
  expect.error(function()
    resolve_config({ explain = { deep_timeout_ms = timeout } }, nil)
  end, 'explain%.deep_timeout_ms: expected a whole number of milliseconds of at least 1')
end

T['resolve_config()']['takes the fix settings from either source: Sonnet, effort high and 300000 ms by default'] = function()
  local from_global = resolve_config(
    { explain = { fix_model = 'opus', fix_effort = 'max', fix_timeout_ms = 1000 } },
    nil
  )
  local from_setup = resolve_config(
    { explain = { fix_model = 'opus', fix_effort = 'max', fix_timeout_ms = 1000 } },
    { explain = { fix_model = 'haiku', fix_effort = 'low', fix_timeout_ms = 1 } }
  )
  local defaults = resolve_config(nil, nil).explain

  eq({
    from_global.explain.fix_model,
    from_global.explain.fix_effort,
    from_global.explain.fix_timeout_ms,
  }, { 'opus', 'max', 1000 })
  eq({
    from_setup.explain.fix_model,
    from_setup.explain.fix_effort,
    from_setup.explain.fix_timeout_ms,
  }, { 'haiku', 'low', 1 })
  eq(
    { defaults.fix_model, defaults.fix_effort, defaults.fix_timeout_ms },
    { 'sonnet', 'high', 300000 }
  )
end

T['resolve_config()']['refuses a fix model that is not a non-empty string'] = MiniTest.new_set({
  parametrize = { { '' }, { 5 }, { false }, { { 'sonnet' } } },
})

T['resolve_config()']['refuses a fix model that is not a non-empty string']['as explain.fix_model'] = function(
  model
)
  expect.error(function()
    resolve_config({ explain = { fix_model = model } }, nil)
  end, 'explain%.fix_model: expected a non%-empty string naming a model')
end

T['resolve_config()']['refuses a fix effort that is not low, medium, high, xhigh or max'] =
  MiniTest.new_set({
    parametrize = { { '' }, { 'highest' }, { 'High' }, { 5 }, { false } },
  })

T['resolve_config()']['refuses a fix effort that is not low, medium, high, xhigh or max']['as explain.fix_effort'] = function(
  effort
)
  expect.error(function()
    resolve_config({ explain = { fix_effort = effort } }, nil)
  end, 'explain%.fix_effort: expected one of low, medium, high, xhigh, max')
end

T['resolve_config()']['refuses a fix timeout that is not a whole number of milliseconds of at least 1'] =
  MiniTest.new_set({
    parametrize = { { 0 }, { -5 }, { 2.5 }, { '100' }, { false }, { math.huge } },
  })

T['resolve_config()']['refuses a fix timeout that is not a whole number of milliseconds of at least 1']['as explain.fix_timeout_ms'] = function(
  timeout
)
  expect.error(function()
    resolve_config({ explain = { fix_timeout_ms = timeout } }, nil)
  end, 'explain%.fix_timeout_ms: expected a whole number of milliseconds of at least 1')
end

--- Settings of `write` given for each of its keys.
local WRITE_SETTINGS = {
  model = 'sonnet',
  timeout_ms = 1000,
  deep_model = 'opus',
  deep_effort = 'max',
  deep_timeout_ms = 2000,
}

T['resolve_config()']['takes the write settings from either source: Haiku, Sonnet at effort high, 120000 and 300000 ms by default'] = function()
  local from_global = resolve_config({ write = WRITE_SETTINGS }, nil)
  local from_setup = resolve_config(
    { write = { model = 'opus' } },
    { write = vim.tbl_extend('force', WRITE_SETTINGS, { model = 'haiku', deep_effort = 'low' }) }
  )

  eq(from_global.write, WRITE_SETTINGS)
  eq(
    from_setup.write,
    vim.tbl_extend('force', WRITE_SETTINGS, { model = 'haiku', deep_effort = 'low' })
  )
  eq(resolve_config(nil, nil).write, {
    model = 'haiku',
    timeout_ms = 120000,
    deep_model = 'sonnet',
    deep_effort = 'high',
    deep_timeout_ms = 300000,
  })
end

--- What a setting of `write` that is not a whole number of milliseconds of
--- at least 1 is refused with.
local NOT_MILLISECONDS = 'expected a whole number of milliseconds of at least 1'

T['resolve_config()']['refuses a write setting that is not what it takes'] = MiniTest.new_set({
  parametrize = {
    { 'model', '', 'write%.model: expected a non%-empty string naming a model' },
    { 'model', 5, 'write%.model: expected a non%-empty string naming a model' },
    { 'deep_model', false, 'write%.deep_model: expected a non%-empty string naming a model' },
    {
      'deep_effort',
      'highest',
      'write%.deep_effort: expected one of low, medium, high, xhigh, max',
    },
    { 'deep_effort', 'High', 'write%.deep_effort: expected one of low, medium, high, xhigh, max' },
    { 'timeout_ms', 0, 'write%.timeout_ms: ' .. NOT_MILLISECONDS },
    { 'timeout_ms', 2.5, 'write%.timeout_ms: ' .. NOT_MILLISECONDS },
    { 'deep_timeout_ms', '100', 'write%.deep_timeout_ms: ' .. NOT_MILLISECONDS },
    { 'deep_timeout_ms', math.huge, 'write%.deep_timeout_ms: ' .. NOT_MILLISECONDS },
  },
})

T['resolve_config()']['refuses a write setting that is not what it takes']['as'] = function(
  key,
  value,
  refusal
)
  expect.error(function()
    resolve_config({ write = { [key] = value } }, nil)
  end, refusal)
end

T['resolve_config()']['takes the prompt that sends marked issues from either source, a request to check them by default'] = function()
  local from_global = resolve_config({ explain = { issues_prompt = 'Check these:' } }, nil)
  local from_setup = resolve_config(
    { explain = { issues_prompt = 'Check these:' } },
    { explain = { issues_prompt = 'Fix these:' } }
  )

  eq(from_global.explain.issues_prompt, 'Check these:')
  eq(from_setup.explain.issues_prompt, 'Fix these:')
  eq(
    resolve_config(nil, nil).explain.issues_prompt,
    'Some issues were found in this code, can you check and propose a fix if the issue holds:'
  )
end

T['resolve_config()']['refuses an issues prompt that is not a non-empty string'] =
  MiniTest.new_set({
    parametrize = { { '' }, { 5 }, { false }, { { 'Check' } } },
  })

T['resolve_config()']['refuses an issues prompt that is not a non-empty string']['as explain.issues_prompt'] = function(
  prompt
)
  expect.error(function()
    resolve_config({ explain = { issues_prompt = prompt } }, nil)
  end, 'explain%.issues_prompt: expected a non%-empty string')
end

T['resolve_config()']['returns a key no setting knows, rather than refusing it'] = function()
  local resolved, unknown_keys = resolve_config({ prefx = ',' }, nil)

  eq(resolved, DEFAULTS)
  eq(unknown_keys, { 'prefx' })
end

T['resolve_config()']['names an unknown key inside a section by its full path'] = function()
  local _, unknown_keys = resolve_config({ claude = { command = { 'my-claude' } } }, nil)

  eq(unknown_keys, { 'claude.command' })
end

T['resolve_config()']['returns a dotted top-level key as unknown, never as its setting'] = function()
  local resolved, unknown_keys = resolve_config({ ['layout.report_height'] = 5 }, nil)

  eq(resolved, DEFAULTS)
  eq(unknown_keys, { 'layout.report_height' })
end

T['resolve_config()']['returns an unknown key of the setup() options too'] = function()
  local _, unknown_keys = resolve_config(nil, { autostrat = false })

  eq(unknown_keys, { 'autostrat' })
end

T['resolve_config()']["takes the classes of commands from either source, the plan's four by default"] = function()
  local from_global = resolve_config({ office = { commands = { tests = { 'just check' } } } }, nil)
  local from_setup = resolve_config(
    { office = { commands = { tests = { 'just check' } } } },
    { office = { commands = { reading = { 'cat' } } } }
  )

  eq(from_global.office.commands, { tests = { 'just check' } })
  eq(from_setup.office.commands, { reading = { 'cat' } })
  eq(resolve_config(nil, nil).office, DEFAULTS.office)
end

T['resolve_config()']['takes a class of commands that has no match, and one with a glob and a Lua pattern'] = function()
  local commands = {
    tests = {},
    reading = { 'cat *.md', { lua_pattern = '^less%s' } },
  }

  local resolved = resolve_config({ office = { commands = commands } }, nil)

  eq(resolved.office.commands, commands)
end

T['resolve_config()']['refuses classes of commands that are not a table of lists of matches'] =
  MiniTest.new_set({
    parametrize = {
      { 'make test' },
      { { 'make test' } },
      { { building = { 'make' } } },
      { { tests = 'make test' } },
      { { tests = { '' } } },
      { { tests = { 5 } } },
      { { tests = { {} } } },
      { { tests = { { lua_pattern = 5 } } } },
      { { tests = { { lua_pattern = '[' } } } },
      { { tests = { { lua_pattern = '^make', glob = 'x' } } } },
      { false },
    },
  })

T['resolve_config()']['refuses classes of commands that are not a table of lists of matches']['as office.commands'] = function(
  commands
)
  expect.error(function()
    resolve_config({ office = { commands = commands } }, nil)
  end, 'office%.commands: expected')
end

--- Lua patterns the setting refuses: Lua cannot read them whole, or they hold
--- more than one repetition (`*`, `+`, `-`) and could take seconds.
local REFUSED_PATTERNS = {
  { '[' },
  { 'a[' },
  { 'test[' },
  { 'make [' },
  { '[^' },
  { '[a-' },
  { 'a%' },
  { 'test%' },
  { 'a%b' },
  { 'a%bx' },
  { 'a%f' },
  { 'a%fx' },
  { 'a%f[' },
  { 'test(' },
  { 'te(st' },
  { 'test)' },
  { '(a))' },
  { 'a%1' },
  { '(a)%2' },
  { '(a%1)' },
  { '%0' },
  { '.-.-x' },
  { '^a.*b.*c' },
  { '%d+%.%d+' },
  { 'a*b+' },
}

T['resolve_config()']['refuses a Lua pattern of the commands that Lua cannot read whole, or that repeats twice'] =
  MiniTest.new_set({
    parametrize = REFUSED_PATTERNS,
  })

T['resolve_config()']['refuses a Lua pattern of the commands that Lua cannot read whole, or that repeats twice']['as office.commands'] = function(
  pattern
)
  expect.error(function()
    resolve_config({ office = { commands = { tests = { { lua_pattern = pattern } } } } }, nil)
  end, 'office%.commands: expected')
end

--- Lua patterns the setting takes.
local ACCEPTED_PATTERNS = {
  { '^make%s+test' },
  { 'make test$' },
  { '^cat%s[%w_-]+' },
  { '[]]' },
  { '[^]]' },
  { '[%]]' },
  { '%[x%]' },
  { '(%w+)' },
  { '()' },
  { '(a)%1' },
  { '%b()' },
  { '%f[%w]make' },
  { 'a?' },
  { '%a?x' },
  { '[%w_]?x' },
  { '[%w%-]*' },
  { '$a' },
  { 'a$b' },
  { '*a' },
  { '+' },
}

T['resolve_config()']['takes a Lua pattern of the commands that Lua reads whole and that repeats once at most'] =
  MiniTest.new_set({
    parametrize = ACCEPTED_PATTERNS,
  })

T['resolve_config()']['takes a Lua pattern of the commands that Lua reads whole and that repeats once at most']['as office.commands'] = function(
  pattern
)
  local commands = { tests = { { lua_pattern = pattern } } }

  local resolved = resolve_config({ office = { commands = commands } }, nil)

  eq(resolved.office.commands, commands)
end

T['resolve_config()']['says what is wrong with a Lua pattern of the commands'] = function()
  expect.error(function()
    resolve_config({ office = { commands = { tests = { { lua_pattern = 'test%' } } } } }, nil)
  end, 'office%.commands: expected.*the pattern ends with')
  expect.error(function()
    resolve_config({ office = { commands = { tests = { { lua_pattern = '.-.-x' } } } } }, nil)
  end, 'office%.commands: expected.*repeat')
end

T['lua_pattern_problem()'] = MiniTest.new_set()

--- Lua patterns with more than one repetition item (`*`, `+`, `-` and `?`),
--- the second of which makes the cost grow with the text, or exponentially.
local PATTERNS_THAT_REPEAT_TWICE = {
  { '.-.-x' },
  { 'a?b?' },
  { 'a?b?c?d?' },
  { '.?.?x' },
  { '%s+%d+' },
  { '%a*%a*%a*' },
  { '[%w_]+[%w_]?' },
  { 'x*(y+)' },
  { ('.?'):rep(24) .. 'x' },
}

T['lua_pattern_problem()']['says what is wrong with a pattern that repeats twice, whichever the items'] =
  MiniTest.new_set({
    parametrize = PATTERNS_THAT_REPEAT_TWICE,
  })

T['lua_pattern_problem()']['says what is wrong with a pattern that repeats twice, whichever the items']['pattern'] = function(
  pattern
)
  eq(type(config.lua_pattern_problem(pattern)), 'string')
end

T['lua_pattern_problem()']['says nothing of a pattern Lua reads whole that repeats once at most'] = function()
  eq(config.lua_pattern_problem('^make%s+test'), nil)
end

T['lua_pattern_problem()']['says what is wrong with a pattern Lua cannot read'] = function()
  eq(type(config.lua_pattern_problem('test%')), 'string')
end

T['lua_pattern_problem()']['says what is wrong with a pattern that repeats twice'] = function()
  eq(type(config.lua_pattern_problem('.-.-x')), 'string')
end

T['resolve_config()']['takes the office’s idle time from either source, three minutes by default'] = function()
  local from_global = resolve_config({ office = { idle_ms = 5000 } }, nil)
  local from_setup = resolve_config(
    { office = { idle_ms = 5000 } },
    { office = { idle_ms = 90000 } }
  )

  eq(from_global.office.idle_ms, 5000)
  eq(from_setup.office.idle_ms, 90000)
  eq(resolve_config(nil, nil).office.idle_ms, 180000)
end

T['resolve_config()']['turns the office’s idle countdown off with false'] = function()
  eq(resolve_config({ office = { idle_ms = false } }, nil).office.idle_ms, false)
end

T['resolve_config()']['refuses an office idle time that is no whole number of at least 1, and not false'] =
  MiniTest.new_set({
    parametrize = { { 0 }, { -5 }, { 1.5 }, { '3000' }, { true }, { math.huge }, { {} } },
  })

T['resolve_config()']['refuses an office idle time that is no whole number of at least 1, and not false']['as office.idle_ms'] = function(
  idle_ms
)
  expect.error(function()
    resolve_config({ office = { idle_ms = idle_ms } }, nil)
  end, 'office%.idle_ms: expected a whole number of at least 1, or false')
end

T['resolve_config()']['takes the office’s pack from either source, the default pack by default'] = function()
  local from_global = resolve_config({ office = { pack = 'harbour' } }, nil)
  local from_setup = resolve_config(
    { office = { pack = 'harbour' } },
    { office = { pack = { 'harbour', 'default' } } }
  )

  eq(from_global.office.pack, 'harbour')
  eq(from_setup.office.pack, { 'harbour', 'default' })
  eq(resolve_config(nil, nil).office.pack, 'default')
end

T['resolve_config()']['refuses an office pack that is no name and no list of names'] =
  MiniTest.new_set({
    parametrize = {
      { '' },
      { {} },
      { { '' } },
      { { 1 } },
      { 5 },
      { false },
      { 'a/b' },
      { '../x' },
      { 'a b' },
      { { 'ok', 'a/b' } },
    },
  })

T['resolve_config()']['refuses an office pack that is no name and no list of names']['as office.pack'] = function(
  pack
)
  expect.error(function()
    resolve_config({ office = { pack = pack } }, nil)
  end, 'office%.pack: expected a name of letters, digits, _ and %-, or a list of names')
end

T['resolve_config()']['takes the art files of the office’s pieces from either source, none by default'] = function()
  local from_global = resolve_config({ office = { pieces = { desk = '/my/desk.txt' } } }, nil)
  local from_setup = resolve_config(
    { office = { pieces = { desk = '/my/desk.txt' } } },
    { office = { pieces = { door = '/my/door.txt' } } }
  )

  eq(from_global.office.pieces, { desk = '/my/desk.txt' })
  eq(from_setup.office.pieces, { door = '/my/door.txt' })
  eq(resolve_config(nil, nil).office.pieces, {})
end

T['resolve_config()']['refuses office pieces that are no table of names and files'] =
  MiniTest.new_set({
    parametrize = {
      { 'desk.txt' },
      { { 'desk.txt' } },
      { { desk = 5 } },
      { { desk = '' } },
      { false },
    },
  })

T['resolve_config()']['refuses office pieces that are no table of names and files']['as office.pieces'] = function(
  pieces
)
  expect.error(function()
    resolve_config({ office = { pieces = pieces } }, nil)
  end, 'office%.pieces: expected a table of piece names and art files')
end

T['resolve_config()']['lists an office key no setting knows'] = function()
  local _, unknown_keys = resolve_config({ office = { packs = 'x', pack = 'default' } }, nil)

  eq(unknown_keys, { 'office.packs' })
end

T['resolve_config()']['takes the office table unchecked, and gives no office, when it is handed no office settings'] = function()
  local resolved, unknown_keys = config.resolve_config(
    { office = { pack = 5, packs = 'x' } },
    { office = { idle_ms = 'soon' } }
  )

  eq({ office = resolved.office, unknown_keys = unknown_keys }, { unknown_keys = {} })
end

T['resolve_config()']['checks each office setting at its place among aineo’s, as before the office had settings of its own'] = function()
  expect.error(function()
    resolve_config({ office = { idle_ms = 'soon' }, explain = { model = 5 } }, nil)
  end, 'office%.idle_ms: ')
  expect.error(function()
    resolve_config({ office = { commands = 5 }, write = { model = 5 } }, nil)
  end, 'write%.model: ')
end

T['resolve_config()']['resolves an office setting aineo gives no place, after aineo’s own'] = function()
  local office_settings = vim.list_extend(vim.deepcopy(OFFICE_SETTINGS), {
    { name = 'office.lamps', default = 3, validator = 'number' },
  })

  local resolved = config.resolve_config({ office = { lamps = 5 } }, nil, office_settings)

  eq(resolved.office.lamps, 5)
end

T['resolve_config()']['lists each unknown key once, in sorted order'] = function()
  local _, unknown_keys = resolve_config(
    { zeta = 1, alpha = 1, mu = 1, delta = 1, omega = 1 },
    { alpha = 2, beta = 2 }
  )

  eq(unknown_keys, { 'alpha', 'beta', 'delta', 'mu', 'omega', 'zeta' })
end

T['resolve_config()']['shares no table with the sources'] = function()
  local setup_options = { claude = { cmd = { 'my-claude' } } }
  local resolved = resolve_config(nil, setup_options)

  resolved.claude.cmd[1] = 'changed by a caller'

  eq(setup_options.claude.cmd, { 'my-claude' })
end

T['resolve_config()']['shares no table with the defaults between resolutions'] = function()
  local first = resolve_config(nil, nil)
  first.claude.cmd[1] = 'changed by a caller'

  local second = resolve_config(nil, nil)

  eq(second.claude.cmd, { 'claude' })
end

return T
