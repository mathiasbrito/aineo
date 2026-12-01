--- Reads a tab's window tree, as `winlayout()` gives it, for the layout: which
--- windows lie in the columns between two others, and which nodes the
--- layout's bands stack from top to bottom when it lies vertically.

local M = {}

--- The windows of a node of the tree, left to right and top to bottom.
---
---@param node table a `{ 'leaf', window }`, `{ 'row', nodes }` or `{ 'col', nodes }` node
---@return integer[] windows
local function windows_of(node)
  if node[1] == 'leaf' then
    return { node[2] }
  end
  local windows = {}
  for _, child in ipairs(node[2]) do
    vim.list_extend(windows, windows_of(child))
  end
  return windows
end

--- Whether `node` holds every window of `windows`.
---
---@param node table
---@param windows integer[]
---@return boolean
local function holds_all(node, windows)
  local held = windows_of(node)
  return vim.iter(windows):all(function(window)
    return vim.list_contains(held, window)
  end)
end

--- The deepest node of `kind` in `tree` that holds every window of
--- `windows`, or `nil` when none does.
---
---@param tree table
---@param windows integer[]
---@param kind 'row'|'col'
---@return table|nil node a `{ kind, nodes }` node of `tree`
local function deepest_holding(tree, windows, kind)
  local found = nil
  local node = holds_all(tree, windows) and tree or nil
  while node do
    if node[1] == kind then
      found = node
    end
    node = node[1] ~= 'leaf'
        and vim.iter(node[2]):find(function(child)
          return holds_all(child, windows)
        end)
      or nil
  end
  return found
end

--- The deepest row of `tree` that holds every window of `windows`, or `nil`
--- when no row does. A window across the whole screen, such as one opened
--- with `:botright split`, puts that row below a column, not at the top of
--- the tree.
---
---@param tree table
---@param windows integer[]
---@return table|nil row a `{ 'row', nodes }` node of `tree`
local function deepest_row_holding(tree, windows)
  return deepest_holding(tree, windows, 'row')
end

--- The position among `columns` of the column holding `window`, or `nil`.
---
---@param columns table[] the nodes of a row
---@param window integer|nil
---@return integer|nil position
local function column_holding(columns, window)
  for position, column in ipairs(columns) do
    if vim.list_contains(windows_of(column), window) then
      return position
    end
  end
  return nil
end

--- Whether the column holding `window` is the outermost on `edge` in the
--- deepest row of `tree` that holds every window of `held`. True when no row
--- holds them all or the row's columns do not hold `window`: nothing is then
--- out of place for a caller to correct.
---
---@param tree table `winlayout()`'s tree of the tab holding `held`
---@param held integer[] the windows the row must hold, `window` among them
---@param window integer
---@param edge 'left'|'right'
---@return boolean
function M.is_outermost(tree, held, window, edge)
  local row = deepest_row_holding(tree, held)
  local position = row and column_holding(row[2], window)
  if not position then
    return true
  end
  return position == (edge == 'left' and 1 or #row[2])
end

--- The windows, left to right and top to bottom, of the column that holds
--- `window` in the deepest row of `tree` that holds every window of `held`;
--- none when no row holds them all or the row's columns do not hold `window`.
---
---@param tree table `winlayout()`'s tree of the tab holding `held`
---@param held integer[] the windows the row must hold, one at least
---@param window integer
---@return integer[] windows
function M.windows_of_column_holding(tree, held, window)
  local row = deepest_row_holding(tree, held)
  local position = row and column_holding(row[2], window)
  return position and windows_of(row[2][position]) or {}
end

---@class aineo.layout.ColumnBounds
---@field held integer[] the windows the row must hold, one at least
---@field left? integer the window whose column bounds the others on the left
---@field right? integer the window whose column bounds the others on the right

--- The windows, top to bottom, of the columns right of `bounds.left`'s column
--- and left of `bounds.right`'s, in the deepest row of `tree` that holds every
--- window of `bounds.held`. With no `left`, every column left of `right`'s
--- counts; with no `right`, every column right of `left`'s. None when no row
--- holds them all.
---
---@param tree table `winlayout()`'s tree of the tab holding `bounds.held`
---@param bounds aineo.layout.ColumnBounds
---@return integer[] windows
function M.windows_between(tree, bounds)
  local row = deepest_row_holding(tree, bounds.held)
  if not row then
    return {}
  end
  local columns = row[2]
  local left = column_holding(columns, bounds.left)
  local right = column_holding(columns, bounds.right)
  local windows = {}
  for position = left and left + 1 or 1, right and right - 1 or #columns do
    vim.list_extend(windows, windows_of(columns[position]))
  end
  return windows
end

--- The windows of the row of `tree` whose child is the window `window` on
--- its own, left to right and top to bottom; none when no row has it as a
--- child.
---
---@param tree table
---@param window integer
---@return integer[] windows
function M.windows_of_row_around(tree, window)
  if tree[1] == 'leaf' then
    return {}
  end
  local children = tree[2]
  local has_window = vim.iter(children):any(function(child)
    return child[1] == 'leaf' and child[2] == window
  end)
  if has_window then
    return tree[1] == 'row' and windows_of(tree) or {}
  end
  for _, child in ipairs(children) do
    local found = M.windows_of_row_around(child, window)
    if #found > 0 then
      return found
    end
  end
  return {}
end

---@class aineo.layout.StackedNode
---@field windows integer[] the node's windows, left to right and top to bottom
---@field window? integer the window whose height is the node's: the node itself when it is one window, else a window that lies in the row alone, as its own child; none when every child of the row is split

--- The window of `node` whose height is the node's: the node's own when it
--- is a leaf, else the first child of the row that is a leaf; `nil` when
--- there is none.
---
---@param node table
---@return integer|nil window
local function height_window_of(node)
  if node[1] == 'leaf' then
    return node[2]
  end
  local leaf = vim.iter(node[2]):find(function(child)
    return child[1] == 'leaf'
  end)
  return leaf and leaf[2] or nil
end

--- The nodes, top to bottom, of the deepest column of `tree` that holds
--- every window of `held`: each with its windows and the window whose
--- height is the node's. None when no column holds them all.
---
---@param tree table `winlayout()`'s tree of the tab holding `held`
---@param held integer[] the windows the column must hold, one at least
---@return aineo.layout.StackedNode[] nodes
function M.stacked_nodes(tree, held)
  local column = deepest_holding(tree, held, 'col')
  if not column then
    return {}
  end
  return vim.tbl_map(function(node)
    return { windows = windows_of(node), window = height_window_of(node) }
  end, column[2])
end

return M
