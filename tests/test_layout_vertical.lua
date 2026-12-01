local MiniTest = require('mini.test')
local layout = dofile('tests/helpers/layout.lua')

local eq = MiniTest.expect.equality
local expect = MiniTest.expect

local child = MiniTest.new_child_neovim()

local T = MiniTest.new_set({ hooks = { post_once = child.stop } })

--- A portrait screen: fewer columns than twice its lines.
local COLUMNS = 80
local LINES = 62

--- The rows the windows share on that screen, their status lines included:
--- every line but the command line's.
local ROWS = LINES - 1

--- The width the explorer column is handed.
local WIDTH = 24

--- Starts the child afresh on the portrait screen, with the stand-ins and an
--- explorer buffer, and returns them with the arrangement that lays the
--- layout out vertically; `settings` replaces the arrangement's fields it
--- names.
---
---@param settings? table
---@return table buffers `claude`, `report` and `explorer`
---@return table arrangement
local function vertical_arrangement(settings)
  layout.start(child)
  child.o.columns = COLUMNS
  child.o.lines = LINES
  local buffers = layout.stand_ins(child)
  buffers.explorer = layout.named_scratch(child, 'aineo://explorer')
  local arrangement = layout.arrangement(buffers)
  arrangement.orientation = 'vertical'
  arrangement.explorer = buffers.explorer
  arrangement.explorer_column = false
  arrangement.explorer_width = WIDTH
  return buffers, vim.tbl_extend('force', arrangement, settings or {})
end

--- Opens the layout vertically, as `vertical_arrangement()` shapes it, and
--- returns the buffers of its windows and the explorer's.
---
---@param settings? table
---@return table buffers `claude`, `report`, `input` and `explorer`
local function open_vertically(settings)
  local buffers, arrangement = vertical_arrangement(settings)
  layout.open(child, arrangement)
  buffers.input = layout.input_buffer(child)
  return buffers
end

--- The box of the window showing `buffer` in the child's current tab.
---
---@param buffer integer
---@return table box
local function box_of(buffer)
  return layout.box(child, layout.window_showing(child, buffer))
end

--- Shows the file `name`, written under the fixtures, in the layout's file
--- column (`show_file()`), and returns its buffer.
---
---@param name string
---@return integer buffer
local function show_file(name)
  return child.lua_get(
    [[(function(path)
      local buffer = vim.fn.bufadd(path)
      vim.fn.bufload(buffer)
      require('aineo.layout').show_file(buffer)
      return buffer
    end)(...)]],
    { layout.file(name) }
  )
end

T['open() vertically'] = MiniTest.new_set()

T['open() vertically']['stacks the panes band above Claude Code, each the whole width'] = function()
  local buffers = open_vertically()

  local boxes = layout.boxes(child, buffers)

  eq(
    { boxes.report.row, boxes.report.width, boxes.input.width, boxes.claude.width },
    { 0, COLUMNS, COLUMNS, COLUMNS }
  )
  eq(boxes.input.row, boxes.report.row + boxes.report.height + 1)
  eq(boxes.claude.row, boxes.input.row + boxes.input.height + 1)
end

T['open() vertically']['gives the panes band and Claude Code half the rows each'] = function()
  local buffers = open_vertically()

  local boxes = layout.boxes(child, buffers)

  layout.expect_near(boxes.claude.height + 1, ROWS / 2)
  layout.expect_near(boxes.report.height + boxes.input.height + 2, ROWS / 2)
end

T['open() vertically']['puts the explorer column beside the panes column, as tall as its band'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)

  eq(
    { explorer.row, explorer.col, explorer.width, explorer.height },
    { 0, COLUMNS - WIDTH, WIDTH, boxes.report.height + boxes.input.height + 1 }
  )
  eq({ boxes.report.col, boxes.report.width }, { 0, COLUMNS - WIDTH - 1 })
  eq({ boxes.claude.row, boxes.claude.width }, { explorer.row + explorer.height + 1, COLUMNS })
end

T['open() vertically']['puts the explorer column on the left when it is set there'] = function()
  local buffers = open_vertically({ explorer_column = 'left' })

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)

  eq({ explorer.col, explorer.width, boxes.report.col }, { 0, WIDTH, WIDTH + 1 })
  eq(boxes.claude.width, COLUMNS)
end

--- Makes the child's layout's explorer column `column` at `WIDTH`.
---
---@param column string|false
local function set_explorer_column(column)
  child.lua([[require('aineo.layout').set_explorer_column(...)]], { column, WIDTH })
end

T['set_explorer_column() vertically'] = MiniTest.new_set()

T['set_explorer_column() vertically']['opens the explorer column inside the panes band'] = function()
  local buffers = open_vertically()
  show_file('opening.txt')

  set_explorer_column('right')

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)
  eq(
    { explorer.row, explorer.col, explorer.height },
    { 0, COLUMNS - WIDTH, boxes.report.height + boxes.input.height + 1 }
  )
  eq(boxes.claude.width, COLUMNS)
end

T['set_explorer_column() vertically']['gives the panes column the whole width as it closes'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  set_explorer_column(false)

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.report.width, boxes.input.width }, { COLUMNS, COLUMNS })
  eq(layout.window_showing(child, buffers.explorer), vim.NIL)
end

T['open() vertically']['opens a closed panes column again beside the explorer column'] = function()
  local buffers, arrangement = vertical_arrangement({ explorer_column = 'right' })
  layout.open(child, arrangement)
  buffers.input = layout.input_buffer(child)
  layout.close_windows(child, buffers, { 'report', 'input' })

  layout.open(child, arrangement)

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)
  eq({ boxes.report.row, boxes.report.width }, { explorer.row, COLUMNS - WIDTH - 1 })
  eq(boxes.input.row + boxes.input.height, explorer.row + explorer.height)
  eq(boxes.claude.row, explorer.height + 1)
end

--- The window the child's cursor is in.
---
---@return integer window
local function current_window()
  return child.lua_get('vim.api.nvim_get_current_win()')
end

T['mirroring vertically'] = MiniTest.new_set()

T['mirroring vertically']['puts Claude Code at the top, the explorer column on its other side'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  local file = show_file('mirrored.txt')

  child.lua([[require('aineo.layout').set_column_sides('right', 'left')]])

  local boxes = layout.boxes(child, buffers)
  local explorer, band = box_of(buffers.explorer), box_of(file)
  eq({ boxes.claude.row, boxes.claude.width }, { 0, COLUMNS })
  eq({ band.row, band.width }, { boxes.claude.row + boxes.claude.height + 1, COLUMNS })
  eq(
    { explorer.row, explorer.col, boxes.report.col, boxes.report.row },
    { band.row + band.height + 1, 0, WIDTH + 1, explorer.row }
  )
end

T['mirroring vertically']['keeps every window, its buffer and the cursor'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  local windows = vim.tbl_map(function(buffer)
    return layout.window_showing(child, buffer)
  end, { buffers.claude, buffers.report, buffers.input, buffers.explorer })
  local cursor = current_window()

  child.lua([[require('aineo.layout').set_column_sides('right', 'left')]])

  eq(
    vim.tbl_map(function(buffer)
      return layout.window_showing(child, buffer)
    end, { buffers.claude, buffers.report, buffers.input, buffers.explorer }),
    windows
  )
  eq(current_window(), cursor)
end

T['swapping vertically'] = MiniTest.new_set()

T['swapping vertically']['puts Claude Code at the top, the explorer column on its side'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  child.lua([[require('aineo.layout').set_claude_side('right')]])

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)
  eq({ boxes.claude.row, boxes.claude.width }, { 0, COLUMNS })
  eq(
    { explorer.row, explorer.col, boxes.report.row },
    { boxes.claude.row + boxes.claude.height + 1, COLUMNS - WIDTH, explorer.row }
  )
  layout.expect_near(boxes.claude.height + 1, ROWS / 2)
end

T['swapping vertically']['puts Claude Code back at the bottom'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  child.lua([[require('aineo.layout').set_claude_side('right')]])
  child.lua([[require('aineo.layout').set_claude_side('left')]])

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.report.row, boxes.claude.width }, { 0, COLUMNS })
  eq(boxes.claude.row, box_of(buffers.explorer).height + 1)
end

--- Lays the child's layout out in `setting` (`set_orientation()`).
---
---@param setting string
local function set_orientation(setting)
  child.lua([[require('aineo.layout').set_orientation(...)]], { setting })
end

T['set_orientation()'] = MiniTest.new_set()

T['set_orientation()']['lays a horizontal layout out in bands, the file between'] = function()
  local buffers = open_vertically({ orientation = 'horizontal' })
  local file = show_file('switched.txt')

  set_orientation('vertical')

  local boxes = layout.boxes(child, buffers)
  local band = box_of(file)
  eq({ boxes.report.row, boxes.report.width }, { 0, COLUMNS })
  eq({ band.row, band.width }, { boxes.input.row + boxes.input.height + 1, COLUMNS })
  eq({ boxes.claude.row, boxes.claude.width }, { band.row + band.height + 1, COLUMNS })
end

T['set_orientation()']['lays a vertical layout out in columns again'] = function()
  local buffers = open_vertically()
  local file = show_file('back.txt')

  set_orientation('horizontal')

  local boxes = layout.boxes(child, buffers)
  local column = box_of(file)
  eq({ boxes.claude.row, boxes.claude.col }, { 0, 0 })
  eq(column.col, boxes.claude.col + boxes.claude.width + 1)
  eq(boxes.report.col, column.col + column.width + 1)
end

T['set_orientation()']['keeps every window, its buffer, the file split and the cursor'] = function()
  local buffers = open_vertically({ orientation = 'horizontal' })
  local file = show_file('kept.txt')
  layout.enter_window_showing(child, file)
  child.cmd('split')
  local shown = {
    claude = layout.window_showing(child, buffers.claude),
    report = layout.window_showing(child, buffers.report),
    input = layout.window_showing(child, buffers.input),
    files = child.lua_get('vim.fn.win_findbuf(...)', { file }),
  }
  local cursor = current_window()

  set_orientation('vertical')

  eq({
    claude = layout.window_showing(child, buffers.claude),
    report = layout.window_showing(child, buffers.report),
    input = layout.window_showing(child, buffers.input),
    files = child.lua_get('vim.fn.win_findbuf(...)', { file }),
  }, shown)
  eq(current_window(), cursor)
end

T['set_orientation()']['is what open() does, handed another orientation'] = function()
  local buffers, arrangement = vertical_arrangement({ orientation = 'horizontal' })
  layout.open(child, arrangement)
  buffers.input = layout.input_buffer(child)

  layout.open(child, vim.tbl_extend('force', arrangement, { orientation = 'vertical' }))

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.report.row, boxes.report.width, boxes.claude.width }, { 0, COLUMNS, COLUMNS })
end

T['open() vertically']['raises an error naming an orientation it does not take'] = function()
  local _, arrangement = vertical_arrangement({ orientation = 'diagonal' })

  expect.error(function()
    layout.open(child, arrangement)
  end, "arrangement.orientation: expected 'auto', 'horizontal' or 'vertical'")
end

T['set_orientation()']['raises an error naming a value that is no orientation'] = function()
  open_vertically()

  expect.error(function()
    set_orientation('diagonal')
  end, "orientation: expected 'auto', 'horizontal' or 'vertical'")
end

--- A landscape screen: as many columns as twice its lines, or more.
local WIDE_COLUMNS = 160
local WIDE_LINES = 40

--- Resizes the child's screen to `columns` by `lines`, which Neovim follows
--- with `VimResized`.
---
---@param columns integer
---@param lines integer
local function resize(columns, lines)
  child.o.columns = columns
  child.o.lines = lines
end

--- Opens the layout on the landscape screen with `orientation`, and returns
--- the buffers of its windows.
---
---@param orientation string
---@return table buffers
local function open_on_a_wide_screen(orientation)
  local buffers, arrangement = vertical_arrangement({ orientation = orientation })
  resize(WIDE_COLUMNS, WIDE_LINES)
  layout.open(child, arrangement)
  buffers.input = layout.input_buffer(child)
  return buffers
end

--- The kind of the top node of the window tree of the child's tab page
--- `number`, and the window of the last node when that is a window of its
--- own.
---
---@param number integer
---@return { kind: string, last: integer|nil }
local function tree_of_tab(number)
  return child.lua_get(
    [=[(function(number)
      local tree = vim.fn.winlayout(number)
      local last = tree[2][#tree[2]]
      return { kind = tree[1], last = last[1] == 'leaf' and last[2] or nil }
    end)(...)]=],
    { number }
  )
end

T['the auto orientation'] = MiniTest.new_set()

T['the auto orientation']['lays the layout out in bands as the screen turns taller than wide'] = function()
  local buffers = open_on_a_wide_screen('auto')

  resize(COLUMNS, LINES)

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.report.row, boxes.report.width, boxes.claude.width }, { 0, COLUMNS, COLUMNS })
  layout.expect_near(boxes.claude.height + 1, ROWS / 2)
end

T['the auto orientation']['lays the layout out in columns again as the screen turns wide'] = function()
  local buffers = open_on_a_wide_screen('auto')
  resize(COLUMNS, LINES)

  resize(WIDE_COLUMNS, WIDE_LINES)

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.claude.row, boxes.claude.col, boxes.report.row }, { 0, 0, 0 })
  layout.expect_near(boxes.claude.width, WIDE_COLUMNS / 2)
end

T['the auto orientation']['keeps Input’s draft and Claude Code’s terminal'] = function()
  local buffers = open_on_a_wide_screen('auto')
  child.api.nvim_buf_set_lines(buffers.input, 0, -1, true, { 'a draft' })
  local channel = child.lua_get('vim.bo[...].channel', { buffers.claude })

  resize(COLUMNS, LINES)

  eq(child.api.nvim_buf_get_lines(buffers.input, 0, -1, true), { 'a draft' })
  eq(child.lua_get('vim.bo[...].channel', { buffers.claude }), channel)
  eq(box_of(buffers.claude).width, COLUMNS)
end

T['the auto orientation']['lays out the layout of a tab page not shown too'] = function()
  local buffers = open_on_a_wide_screen('auto')
  local claude_window = layout.window_showing(child, buffers.claude)
  child.cmd('tabnew')

  resize(COLUMNS, LINES)

  eq(tree_of_tab(1), { kind = 'col', last = claude_window })
end

T['the auto orientation']['leaves a layout set to lie horizontally in columns'] = function()
  local buffers = open_on_a_wide_screen('horizontal')

  resize(COLUMNS, LINES)

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.claude.row, boxes.claude.col, boxes.report.row }, { 0, 0, 0 })
end

T['the auto orientation']['leaves a layout set to lie vertically in bands'] = function()
  local buffers = open_on_a_wide_screen('vertical')

  resize(COLUMNS, LINES)
  resize(WIDE_COLUMNS, WIDE_LINES)

  local boxes = layout.boxes(child, buffers)
  eq({ boxes.report.row, boxes.claude.width }, { 0, WIDE_COLUMNS })
end

T['zooming vertically'] = MiniTest.new_set()

T['zooming vertically']['gives Input the panes column’s rows, the other bands keeping theirs'] = function()
  local buffers = open_vertically()
  local file = show_file('zoomed.txt')
  local before = { claude = box_of(buffers.claude).height, file = box_of(file).height }
  local column = box_of(buffers.report).height + box_of(buffers.input).height
  layout.enter_window_showing(child, buffers.input)

  child.lua([[require('aineo.layout').toggle_zoom()]])

  eq({
    report = box_of(buffers.report).height,
    input = box_of(buffers.input).height,
    claude = box_of(buffers.claude).height,
    file = box_of(file).height,
  }, { report = 1, input = column - 1, claude = before.claude, file = before.file })
end

T['zooming vertically']['gives the Report the panes column’s rows, the other bands keeping theirs'] = function()
  local buffers = open_vertically()
  local file = show_file('zoomed-report.txt')
  local before = { claude = box_of(buffers.claude).height, file = box_of(file).height }
  local column = box_of(buffers.report).height + box_of(buffers.input).height
  layout.enter_window_showing(child, buffers.report)

  child.lua([[require('aineo.layout').toggle_zoom()]])

  eq({
    report = box_of(buffers.report).height,
    input = box_of(buffers.input).height,
    claude = box_of(buffers.claude).height,
    file = box_of(file).height,
  }, { report = column - 1, input = 1, claude = before.claude, file = before.file })
end

T['zooming vertically']['gives the heights back as it is toggled again'] = function()
  local buffers = open_vertically()
  show_file('unzoomed.txt')
  local before = layout.boxes(child, buffers)
  layout.enter_window_showing(child, buffers.input)

  child.lua([[require('aineo.layout').toggle_zoom()]])
  child.lua([[require('aineo.layout').toggle_zoom()]])

  eq(layout.boxes(child, buffers), before)
end

T['zooming vertically']['zooms Claude Code fully and gives every size back'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  local before = layout.boxes(child, buffers)
  layout.enter_window_showing(child, buffers.claude)

  child.lua([[require('aineo.layout').toggle_full_zoom()]])
  local zoomed = box_of(buffers.claude).height
  child.lua([[require('aineo.layout').toggle_full_zoom()]])

  eq(zoomed > ROWS - 6, true)
  eq(layout.boxes(child, buffers), before)
end

T['resizing vertically'] = MiniTest.new_set()

T['resizing vertically']['keeps the bands’ shares of the rows'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  local file = show_file('resized.txt')

  resize(COLUMNS - 10, LINES + 10)

  local rows = LINES + 10 - 1
  layout.expect_near(box_of(buffers.explorer).height + 1, rows * 0.25)
  layout.expect_near(box_of(file).height + 1, rows * 0.35)
  layout.expect_near(box_of(buffers.claude).height + 1, rows * 0.4)
end

T['the file focus vertically'] = MiniTest.new_set()

T['the file focus vertically']['gives the panes column’s rows to the file band, Claude Code keeping its own'] = function()
  local buffers = open_vertically()
  local file = show_file('focused.txt')
  local claude = box_of(buffers.claude)

  child.lua([[require('aineo.layout').start_file_focus()]])

  local band = box_of(file)
  eq({ band.row, band.width }, { 0, COLUMNS })
  eq(box_of(buffers.claude), claude)
  eq(layout.window_showing(child, buffers.report), vim.NIL)
end

T['the file focus vertically']['leaves the explorer column above the file band, Claude Code keeping its rows'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  local file = show_file('focused-beside.txt')
  local claude = box_of(buffers.claude)

  child.lua([[require('aineo.layout').start_file_focus()]])

  local explorer, band = box_of(buffers.explorer), box_of(file)
  eq({ explorer.row, band.row, band.width }, { 0, explorer.height + 1, COLUMNS })
  eq(box_of(buffers.claude), claude)
end

T['the file focus vertically']['gives the panes column back as it ends'] = function()
  local buffers, arrangement = vertical_arrangement()
  layout.open(child, arrangement)
  buffers.input = layout.input_buffer(child)
  show_file('unfocused.txt')
  local before = layout.boxes(child, buffers)

  child.lua([[require('aineo.layout').start_file_focus()]])
  child.lua([[require('aineo.layout').end_file_focus(...)]], { arrangement })

  eq(layout.boxes(child, buffers), before)
end

T['the run pane vertically'] = MiniTest.new_set()

T['the run pane vertically']['stacks its terminals in the panes band, beside the explorer column'] = function()
  local buffers, arrangement = vertical_arrangement({ explorer_column = 'right' })
  arrangement.run = { buffers = { layout.terminal(child), layout.terminal(child) }, winbar = 'run' }
  layout.open(child, arrangement)

  child.lua([[require('aineo.layout').show_pane('run', ...)]], { arrangement })

  local first, second = box_of(arrangement.run.buffers[1]), box_of(arrangement.run.buffers[2])
  local explorer = box_of(buffers.explorer)
  eq({ first.row, first.width, second.width }, { 0, COLUMNS - WIDTH - 1, COLUMNS - WIDTH - 1 })
  eq(second.row + second.height, explorer.row + explorer.height)
  eq(box_of(buffers.claude).row, explorer.height + 1)
end

T['the file band'] = MiniTest.new_set()

T['the file band']['lies between the panes band and Claude Code, the whole width'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  local file = box_of(show_file('band.txt'))

  local boxes = layout.boxes(child, buffers)
  local explorer = box_of(buffers.explorer)
  eq({ file.row, file.col, file.width }, { explorer.row + explorer.height + 1, 0, COLUMNS })
  eq(boxes.claude.row, file.row + file.height + 1)
end

T['the file band']['takes about a third of the rows, the panes band a quarter, Claude Code the rest'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })

  local file = box_of(show_file('shares.txt'))

  local boxes = layout.boxes(child, buffers)
  layout.expect_near(box_of(buffers.explorer).height + 1, ROWS * 0.25)
  layout.expect_near(file.height + 1, ROWS * 0.35)
  layout.expect_near(boxes.claude.height + 1, ROWS * 0.4)
end

T['the file band']['gives its rows back as it closes'] = function()
  local buffers = open_vertically({ explorer_column = 'right' })
  show_file('closing.txt')

  child.lua([[require('aineo.layout').close_file_column()]])

  local boxes = layout.boxes(child, buffers)
  layout.expect_near(boxes.claude.height + 1, ROWS / 2)
  layout.expect_near(box_of(buffers.explorer).height + 1, ROWS / 2)
end

return T
