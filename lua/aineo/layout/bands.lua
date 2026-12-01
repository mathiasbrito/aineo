--- The bands of the layout lying vertically, stacked from top to bottom:
--- the panes band, the file band while a file or a diff is open, and Claude
--- Code's band; which nodes of the stack each band holds, and the rows each
--- takes.

local columns = require('aineo.layout.columns')
local side = require('aineo.layout.side')

local M = {}

--- The share of the rows the panes band takes with no file band, Claude
--- Code's band taking the rest.
local PANES_SHARE_ALONE = 1 / 2

--- The shares of the rows the panes band and the file band take while the
--- file band is open, Claude Code's band taking the rest.
local PANES_SHARE_WITH_FILE = 0.25
local FILE_SHARE = 0.35

---@class aineo.layout.BandRows
---@field panes integer
---@field file integer
---@field claude integer

--- The rows each band takes of `rows`: half each for the panes band and
--- Claude Code's with no file band; with one, a quarter for the panes band,
--- `FILE_SHARE` for the file band and the rest, about two fifths, for Claude
--- Code's.
---
---@param rows integer
---@param has_file_band boolean
---@return aineo.layout.BandRows
function M.rows_of(rows, has_file_band)
  if not has_file_band then
    local panes = math.floor(rows * PANES_SHARE_ALONE + 0.5)
    return { panes = panes, file = 0, claude = rows - panes }
  end
  local panes = math.floor(rows * PANES_SHARE_WITH_FILE + 0.5)
  local file = math.floor(rows * FILE_SHARE + 0.5)
  return { panes = panes, file = file, claude = rows - panes - file }
end

--- Shares `rows` among parts in proportion to the heights they have now,
--- `current`, each at least one row, the last taking what remains.
---
---@param rows integer
---@param current integer[]
---@return integer[] heights
function M.in_proportion(rows, current)
  local total = vim.iter(current):fold(0, function(sum, height)
    return sum + height
  end)
  local heights, given = {}, 0
  for index = 1, #current - 1 do
    local height = math.max(1, math.floor(rows * current[index] / math.max(total, 1) + 0.5))
    heights[index] = height
    given = given + height
  end
  heights[#current] = math.max(1, rows - given)
  return heights
end

---@class aineo.layout.Bands
---@field panes aineo.layout.StackedNode[] the nodes of the panes band, top to bottom
---@field file aineo.layout.StackedNode[] the nodes of the file band, top to bottom: those between the other two bands
---@field claude aineo.layout.StackedNode[] the nodes of Claude Code's band, top to bottom

--- Whether `node` holds one of `windows`.
---
---@param node aineo.layout.StackedNode
---@param windows integer[]
---@return boolean
local function holds_any(node, windows)
  return vim.iter(node.windows):any(function(window)
    return vim.list_contains(windows, window)
  end)
end

--- The positions in `nodes` of the first and the last node holding one of
--- `windows`, or none.
---
---@param nodes aineo.layout.StackedNode[]
---@param windows integer[]
---@return integer|nil first
---@return integer|nil last
local function span_holding(nodes, windows)
  local first, last = nil, nil
  for position, node in ipairs(nodes) do
    if holds_any(node, windows) then
      first = first or position
      last = position
    end
  end
  return first, last
end

--- The nodes from `first` to `last` of `nodes`; none when either is missing.
---
---@param nodes aineo.layout.StackedNode[]
---@param first integer|nil
---@param last integer|nil
---@return aineo.layout.StackedNode[]
local function slice(nodes, first, last)
  if not (first and last) then
    return {}
  end
  return vim.list_slice(nodes, first, last)
end

--- The windows of a layout lying vertically, as its tab holds them now.
---@class aineo.layout.BandWindows
---@field tab integer the tab page holding them
---@field held integer[] the layout's windows that exist, the explorer column's included, one at least
---@field panes integer[] the windows of the panes band, the explorer column's included
---@field claude integer[] the windows of Claude Code's band
---@field claude_below boolean whether Claude Code's band lies below the panes band

--- The bands of the layout whose windows are `windows`: from the deepest
--- column of their tab that holds them all (`aineo.layout.columns`'
--- `stacked_nodes()`), the nodes holding the windows of each end band, and
--- the file band, the nodes between them; with one of the end bands closed,
--- the nodes past the other on the side the closed one lies. Nodes beyond
--- Claude Code's band, such as a window across the whole screen below it,
--- are in none.
---
---@param windows aineo.layout.BandWindows
---@return aineo.layout.Bands
function M.read(windows)
  local tree = vim.fn.winlayout(vim.api.nvim_tabpage_get_number(windows.tab))
  local nodes = columns.stacked_nodes(tree, windows.held)
  local panes_first, panes_last = span_holding(nodes, windows.panes)
  local claude_first, claude_last = span_holding(nodes, windows.claude)
  local file_first, file_last
  if windows.claude_below then
    file_first = panes_last and panes_last + 1 or 1
    file_last = claude_first and claude_first - 1 or #nodes
  else
    file_first = claude_last and claude_last + 1 or 1
    file_last = panes_first and panes_first - 1 or #nodes
  end
  return {
    panes = slice(nodes, panes_first, panes_last),
    file = file_first <= file_last and slice(nodes, file_first, file_last) or {},
    claude = slice(nodes, claude_first, claude_last),
  }
end

--- The windows of `band` of the layout whose windows are `windows`, top to
--- bottom (`M.read()`).
---
---@param windows aineo.layout.BandWindows
---@param band 'panes'|'file'|'claude'
---@return integer[]
function M.windows_in(windows, band)
  local found = {}
  for _, node in ipairs(M.read(windows)[band]) do
    vim.list_extend(found, node.windows)
  end
  return found
end

--- Where `M.place()` puts the windows of a layout lying vertically.
---@class aineo.layout.BandPlan
---@field claude integer[] the windows of Claude Code's band, top to bottom
---@field claude_edge 'above'|'below' the edge of the screen Claude Code's band goes to, the panes band going to the other
---@field panes integer[] the windows of the panes column, top to bottom
---@field explorer? integer the explorer column's window, to stand beside the panes column in the panes band
---@field explorer_side aineo.layout.Side the side of the panes band the explorer column goes to

--- Moves `windows`, in order, to stack below the first, which goes where
--- `first_place` says: each keeps its buffer, job, cursor and ID.
---
---@param windows integer[]
---@param first_place table the `nvim_win_set_config()` split of the first
local function stack(windows, first_place)
  local above = nil
  for _, window in ipairs(windows) do
    vim.api.nvim_win_set_config(window, above and { split = 'below', win = above } or first_place)
    above = window
  end
end

--- Puts the windows of a layout lying vertically where `plan` says, in one
--- pass over their tab page: Claude Code's band, as wide as the screen, at
--- its edge, and at the other the panes band — the explorer column across
--- the whole width there, and the panes column then moved beside it, on its
--- inner side, so that the two share the band; without the explorer column
--- the panes column across the whole width. Every other window stays where
--- it is, which leaves the file band between the two. The windows move,
--- never their buffers, jobs or cursors.
---
---@param plan aineo.layout.BandPlan
function M.place(plan)
  local panes_edge = plan.claude_edge == 'below' and 'above' or 'below'
  stack(plan.claude, { split = plan.claude_edge, win = -1 })
  if plan.explorer then
    vim.api.nvim_win_set_config(plan.explorer, { split = panes_edge, win = -1 })
    stack(plan.panes, { split = side.opposite(plan.explorer_side), win = plan.explorer })
  else
    stack(plan.panes, { split = panes_edge, win = -1 })
  end
end

--- Whether the explorer column `explorer` stands where `M.place()` puts it:
--- in a row of its tab that holds it and the windows of `panes`, the panes
--- column, and nothing else.
---
---@param tab integer
---@param explorer integer
---@param panes integer[] the panes column's windows
---@return boolean
function M.has_explorer_beside(tab, explorer, panes)
  local tree = vim.fn.winlayout(vim.api.nvim_tabpage_get_number(tab))
  local row = columns.windows_of_row_around(tree, explorer)
  return #row == #panes + 1
    and vim.iter(panes):all(function(window)
      return vim.list_contains(row, window)
    end)
end

--- The rows a node of the stack takes on screen: the height of the window
--- whose height is the node's, its winbar, and the status line or separator
--- below it.
---
---@param node aineo.layout.StackedNode
---@return integer rows
local function rows_of_node(node)
  local info = vim.fn.getwininfo(node.window)[1]
  return info.height + info.winbar + 1
end

--- The height each node of `band` that has a window of its height
--- (`aineo.layout.StackedNode`) takes for the band to take `rows` on
--- screen, in proportion to the heights its nodes have now.
---
---@param band aineo.layout.StackedNode[]
---@param rows integer
---@return { window: integer, height: integer }[] heights
local function heights_in_band(band, rows)
  local nodes = vim.tbl_filter(function(node)
    return node.window ~= nil
  end, band)
  local current, beyond_height = {}, 0
  for index, node in ipairs(nodes) do
    current[index] = vim.api.nvim_win_get_height(node.window)
    beyond_height = beyond_height + rows_of_node(node) - current[index]
  end
  local heights = M.in_proportion(rows - beyond_height, current)
  return vim
    .iter(ipairs(nodes))
    :map(function(index, node)
      return { window = node.window, height = heights[index] }
    end)
    :totable()
end

--- Runs `action`, and returns what it returns, with none of the tiled
--- windows of `tab` keeping its height (`'winfixheight'`) while it runs, each
--- given back its own after, an error `action` raises included. The bands
--- share one column of the tab, where Neovim takes the rows a window is
--- given from the next window below it that does not keep its height — the
--- file band's, whatever lies between — and, with none kept, from the window
--- right next to it, which heights set in order from the top expect.
---
---@generic T
---@param tab integer
---@param action fun(): T
---@return T result
function M.sizing_in_order(tab, action)
  local kept = vim.tbl_filter(function(window)
    return vim.api.nvim_win_get_config(window).relative == '' and vim.wo[window].winfixheight
  end, vim.api.nvim_tabpage_list_wins(tab))
  for _, window in ipairs(kept) do
    vim.wo[window].winfixheight = false
  end
  local succeeded, result = pcall(action)
  for _, window in ipairs(vim.tbl_filter(vim.api.nvim_win_is_valid, kept)) do
    vim.wo[window].winfixheight = true
  end
  if not succeeded then
    error(result, 0)
  end
  return result
end

--- Gives the bands of the layout whose windows are `windows` their shares
--- of the rows they hold together (`M.rows_of()`), each node of a band in
--- proportion to the height it has. The heights are set from the top down
--- but for the last node's, which takes what remains, so that each window
--- gives or takes its rows from the one below it, as it does while no window
--- keeps its height (`M.sizing_in_order()`). Changes nothing while the panes
--- band or Claude Code's is closed.
---
---@param windows aineo.layout.BandWindows
function M.size(windows)
  local now = M.read(windows)
  if #now.panes == 0 or #now.claude == 0 then
    return
  end
  local order = windows.claude_below and { 'panes', 'file', 'claude' }
    or { 'claude', 'file', 'panes' }
  local rows = 0
  for _, name in ipairs(order) do
    for _, node in ipairs(now[name]) do
      rows = node.window and rows + rows_of_node(node) or rows
    end
  end
  local shares = M.rows_of(rows, #now.file > 0)
  local heights = {}
  for _, name in ipairs(order) do
    vim.list_extend(heights, heights_in_band(now[name], shares[name]))
  end
  for index = 1, #heights - 1 do
    vim.api.nvim_win_set_height(heights[index].window, heights[index].height)
  end
end

return M
