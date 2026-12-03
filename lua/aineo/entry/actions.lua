--- What `:Aineo`'s arguments do, and the actions of tabs themselves: move to
--- a tab, claim a session in the current tab, close the current tab.

local cheatsheets = require('aineo.entry.cheatsheet')
local explorer_column = require('aineo.entry.explorer_column')
local finding = require('aineo.entry.finding')
local layout_orientation = require('aineo.entry.layout_orientation')
local layout_side = require('aineo.entry.layout_side')
local offices = require('aineo.entry.office')
local opening = require('aineo.entry.opening')
local panel_numbers = require('aineo.entry.panel_numbers')
local quitting = require('aineo.entry.quitting')
local registry = require('aineo.entry.registry')
local reopening = require('aineo.entry.reopening')
local settings = require('aineo.entry.settings')
local shared_terminals = require('aineo.entry.shared_terminals')
local one_tab = require('aineo.entry.tab')

local M = {}

--- What `:Aineo tab {n}` tells the user, as a warning, when there is no tab
--- page `n`: the number as the user typed it.
---
---@param typed string
---@return string
local function no_such_tab(typed)
  return ('aineo: no tab %s'):format(typed)
end

--- Moves to the tab page `number`, as `{n}gt` counts them, an aineo tab or
--- not; the cursor lands where it was in that tab page. With no such tab page
--- it moves nowhere and warns the user, naming the number as `typed`, which
--- is `number` as it is written when not given.
---
---@param number number
---@param typed? string
local function jump_to_tab(number, typed)
  local page = vim.api.nvim_list_tabpages()[number]
  if not page then
    vim.notify(no_such_tab(typed or tostring(number)), vim.log.levels.WARN)
    return
  end
  vim.api.nvim_set_current_tabpage(page)
end

--- What `:Aineo claim {id}` does: claims the session in the current tab
--- (`aineo.entry.Tab`'s `claim_session()`); but when another tab of this
--- Neovim runs that session, moves to that tab instead and claims nothing.
---
---@param id string
local function claim_in_current_tab(id)
  if not require('aineo.claude').is_session_id(id) then
    error((':Aineo claim takes a Claude session id, not %s'):format(id), 0)
  end
  local tab = opening.acting_tab()
  local running = vim.iter(registry.tab_list):find(function(other)
    return other ~= tab and other.is_bound() and other.runs_session(id)
  end)
  if running then
    vim.api.nvim_set_current_tabpage(running.page())
    registry.last_used_tab = running
    return
  end
  tab.claim_session(id)
end

--- What `:Aineo tab close` tells the user, as a warning, from a tab page
--- that is none of aineo's.
local NO_TAB_TO_CLOSE = 'aineo: this tab holds no Claude Code session'

--- What `:Aineo tab close` does. In an aineo tab, while another aineo tab
--- remains, it closes the tab page, which releases the tab and stops its
--- Claude Code as quitting stops it (`close_tabs_of_closed_pages()`), after
--- asking once when the tab's run pane runs processes, which the close stops
--- with it, and keeping the tab if the user cancels. In the last aineo tab it
--- quits Neovim as `:qa` does, which asks about the processes of the run panes
--- (`aineo.entry.quitting`) and refuses while a buffer has unsaved changes,
--- and nothing is stopped then, and otherwise stops every Claude Code as
--- quitting stops it. From a tab page that is none of aineo's it closes
--- nothing and tells the user so.
local function close_current_tab()
  local current = registry.tab_of_current_page()
  if not current then
    vim.notify(NO_TAB_TO_CLOSE, vim.log.levels.WARN)
    return
  end
  local remaining = vim
    .iter(registry.tab_list)
    :filter(function(tab)
      return tab.is_bound()
    end)
    :totable()
  if #remaining > 1 then
    if quitting.confirm_closing(current) then
      vim.cmd.tabclose()
    end
  else
    vim.cmd.qall()
  end
end

--- The arguments of `:Aineo` that open a tab's pieces when none is open: the
--- first run of one in an editor reopens the folder's tabs first
--- (`reopen_folder_tabs()`), so that the list is not replaced by the one
--- session it opens.
local REOPENS_TABS_FIRST = {
  claude = true,
  report = true,
  input = true,
  ['pane agent'] = true,
  ['pane changes'] = true,
  ['pane explorer'] = true,
  ['pane walkthrough'] = true,
}

--- What each of `:Aineo`'s arguments that runs an action does, by the
--- argument, its words joined by a space (`tab new`): the actions that act on
--- a tab (`aineo.entry.Tab`'s `actions`) on the tab to act on
--- (`acting_tab()`), and the actions of tabs themselves.
---@type table<string, fun()>
local ACTIONS = {}

for _, argument in ipairs({
  'send',
  'claim',
  'report',
  'input',
  'claude',
  'claude-numbers',
  'sessions',
  'new',
  'pane agent',
  'pane changes',
  'pane terminal',
  'pane run',
  'pane explorer',
  'pane walkthrough',
  'run shell',
}) do
  ACTIONS[argument] = function()
    local origin = vim.api.nvim_get_current_buf()
    if REOPENS_TABS_FIRST[argument] then
      reopening.reopen_folder_tabs()
    end
    opening.acting_tab().actions[argument](origin)
  end
end

--- What `:Aineo open` does: the first run in an editor reopens the folder's
--- tabs when it keeps a list of them (`reopen_folder_tabs()`); any other run,
--- and a first run that finds none, opens the layout in the current tab, or
--- restores it, as the tab to act on does.
ACTIONS.open = function()
  if not reopening.reopen_folder_tabs() then
    opening.acting_tab().actions.open()
  end
end

--- What `:Aineo diff close` does: closes the diff of the existing aineo tab to
--- act on (`aineo.entry.opening`'s `existing_acting_tab()`), and never makes
--- a tab. With none, the module's own changes home, which shows no diff,
--- tells the user there is none to close.
ACTIONS['diff close'] = function()
  local tab = opening.existing_acting_tab()
  if tab then
    tab.actions['diff close']()
  else
    require('aineo.changes').close_shown_diff()
  end
end

--- What `:Aineo find` tells the user, as a warning, when there is no aineo tab.
local NO_TAB_TO_FIND_IN = 'aineo: there is no aineo tab to find a file in'

--- What `:Aineo find` does: searches for a file in the folder of the existing
--- aineo tab to act on (`aineo.entry.opening`'s `existing_acting_tab()`,
--- `aineo.entry.finding`), and never makes a tab. With none, tells the user.
ACTIONS.find = function()
  local tab = opening.existing_acting_tab()
  if not tab then
    vim.notify(NO_TAB_TO_FIND_IN, vim.log.levels.WARN)
    return
  end
  finding.find_in(tab)
end

--- What `:Aineo office` tells the user, as a warning, when there is no aineo tab.
local NO_TAB_FOR_OFFICE = 'aineo: there is no aineo tab to show the office in'

--- What `:Aineo office` does: shows the office over the panes column of the
--- layout of the existing aineo tab to act on (`aineo.entry.opening`'s
--- `existing_acting_tab()`, `aineo.entry.office`), and never makes a tab. With
--- none, tells the user.
ACTIONS.office = function()
  local tab = opening.existing_acting_tab()
  if not tab then
    vim.notify(NO_TAB_FOR_OFFICE, vim.log.levels.WARN)
    return
  end
  cheatsheets.close(tab)
  offices.show(tab)
end

--- What `:Aineo cheatsheet` tells the user, as a warning, when there is no
--- aineo tab.
local NO_TAB_FOR_CHEATSHEET = 'aineo: there is no aineo tab to show the cheatsheet in'

--- What `:Aineo cheatsheet` does: shows the cheatsheet over the panes column of
--- the layout of the existing aineo tab to act on (`aineo.entry.opening`'s
--- `existing_acting_tab()`, `aineo.entry.cheatsheet`), or closes it when it
--- shows; never makes a tab. The office that shows closes as the cursor
--- enters the sheet, which covers the office's cells (`aineo.office`). With
--- none, tells the user.
ACTIONS.cheatsheet = function()
  local tab = opening.existing_acting_tab()
  if not tab then
    vim.notify(NO_TAB_FOR_CHEATSHEET, vim.log.levels.WARN)
    return
  end
  cheatsheets.toggle(tab)
end

--- What `:Aineo office reset` does: shows the office of the existing aineo
--- tab to act on (as `:Aineo office`) as if its session began now, every
--- agent forgotten and the main agent walking in (`aineo.entry.office`'s
--- `reset()`), the cheatsheet closed first. With no aineo tab, tells the user.
function M.reset_office()
  local tab = opening.existing_acting_tab()
  if not tab then
    vim.notify(NO_TAB_FOR_OFFICE, vim.log.levels.WARN)
    return
  end
  cheatsheets.close(tab)
  offices.reset(tab)
end

--- What `:Aineo office preview [name]` does: shows the office of the existing
--- aineo tab to act on (as `:Aineo office`) acting out every state in turn
--- with the pack `name`, or the one the setting `office.pack` names
--- (`aineo.entry.office`'s `preview()`). With no aineo tab, tells the user.
---
---@param name? string
function M.preview_office(name)
  local tab = opening.existing_acting_tab()
  if not tab then
    vim.notify(NO_TAB_FOR_OFFICE, vim.log.levels.WARN)
    return
  end
  cheatsheets.close(tab)
  offices.preview(tab, name)
end

--- What `:Aineo zoom` does: zooms the window of the panes column the cursor
--- is in, or gives back the heights it took (`aineo.layout`'s `toggle_zoom()`),
--- in the aineo tab of the current tab page, and never makes a tab. From a tab
--- page that is none of aineo's, the module's own layout, which has no such
--- window there, tells the user so.
ACTIONS.zoom = function()
  local tab = registry.tab_of_current_page()
  if tab then
    tab.actions.zoom()
  else
    require('aineo.layout').toggle_zoom()
  end
end

--- What `:Aineo zoom full` does: zooms the window the cursor is in to every
--- column and row the tab page's other windows can spare, or gives back the
--- sizes they had (`aineo.layout`'s `toggle_full_zoom()`), in the aineo tab of
--- the current tab page, and never makes a tab. From a tab page that is none
--- of aineo's, the module's own layout, which has no window there, tells the
--- user so.
ACTIONS['zoom full'] = function()
  local tab = registry.tab_of_current_page()
  if tab then
    tab.actions['zoom full']()
  else
    require('aineo.layout').toggle_full_zoom()
  end
end

--- What `:Aineo focus` tells the user, as a warning, when the current tab
--- page is none of aineo's.
local NO_TAB_TO_FOCUS = 'aineo: no file focus — the current tab page is not an aineo tab'

--- What `:Aineo focus` does: turns the file focus of the aineo tab of the
--- current tab page on, or off when it is on (`aineo.layout`'s
--- `start_file_focus()` and `end_file_focus()`), and never makes a tab. From
--- a tab page that is none of aineo's it tells the user so and changes
--- nothing.
ACTIONS.focus = function()
  local tab = registry.tab_of_current_page()
  if tab then
    tab.actions.focus()
  else
    vim.notify(NO_TAB_TO_FOCUS, vim.log.levels.WARN)
  end
end

--- Puts Claude Code's column on `side` in every aineo tab whose tab page
--- exists, and records it as the side for the tabs opened later and the
--- layouts restored (`aineo.entry.layout_side`).
---
---@param side aineo.layout.Side
local function put_claude_on(side)
  layout_side.choose(side)
  for _, tab in ipairs(registry.tab_list) do
    if tab.is_bound() then
      tab.homes.layout.set_claude_side(side)
    end
  end
end

--- What `:Aineo layout left` does: puts Claude Code's column on the left of
--- the screen, the panes column on the right, in every aineo tab, for the
--- editor's life.
ACTIONS['layout left'] = function()
  put_claude_on('left')
end

--- What `:Aineo layout right` does: puts Claude Code's column on the right
--- of the screen, the panes column on the left, in every aineo tab, for the
--- editor's life.
ACTIONS['layout right'] = function()
  put_claude_on('right')
end

--- The side Claude Code's column is on in the screen the user sees: that of
--- the aineo tab of the current tab page, else of the tab used last; the side
--- the user chose or the setting names when there is none.
---
---@return aineo.layout.Side
local function side_on_screen()
  local tab = registry.tab_of_current_page() or registry.last_used_tab
  if tab and tab.is_bound() then
    return tab.homes.layout.claude_side()
  end
  return layout_side.current()
end

--- What `:Aineo layout swap` does: puts Claude Code's column on the side it
--- is not on, as the user sees it, in every aineo tab, for the editor's life.
ACTIONS['layout swap'] = function()
  put_claude_on(require('aineo.layout').opposite_side(side_on_screen()))
end

--- What `:Aineo layout mirror` does: flips the whole row end to end as the
--- user sees it, Claude Code's column to the side it is not on and the
--- explorer column, when it is on, to the side it is not on, in every aineo
--- tab whose tab page exists, in one move of the windows for each tab, and
--- records both sides for the editor's life (`aineo.entry.layout_side`,
--- `aineo.entry.explorer_choice`). With no explorer column it does what
--- `:Aineo layout swap` does.
ACTIONS['layout mirror'] = function()
  local layout = require('aineo.layout')
  local claude_side = layout.opposite_side(side_on_screen())
  local explorer_side = explorer_column.side_on_screen()
  explorer_side = explorer_side and layout.opposite_side(explorer_side) or nil
  layout_side.choose(claude_side)
  if explorer_side then
    explorer_column.record_side(explorer_side)
  end
  for _, tab in ipairs(registry.tab_list) do
    if tab.is_bound() then
      tab.homes.layout.set_column_sides(claude_side, explorer_side)
    end
  end
end

--- Lays every aineo tab out as `orientation` says, and records it for the
--- editor's life, for the tabs opened later and the layouts restored
--- (`aineo.entry.layout_orientation`).
---
---@param orientation aineo.layout.OrientationSetting
local function lay_out(orientation)
  layout_orientation.choose(orientation)
  for _, tab in ipairs(registry.tab_list) do
    if tab.is_bound() then
      tab.homes.layout.set_orientation(orientation)
    end
  end
end

--- What `:Aineo layout vertical` does: lays the layout out in bands stacked
--- from top to bottom, in every aineo tab, for the editor's life.
ACTIONS['layout vertical'] = function()
  lay_out('vertical')
end

--- What `:Aineo layout horizontal` does: lays the layout out in columns side
--- by side, in every aineo tab, for the editor's life.
ACTIONS['layout horizontal'] = function()
  lay_out('horizontal')
end

--- What `:Aineo layout auto` does: lays the layout out in bands while the
--- screen is taller than wide and in columns otherwise, in every aineo tab,
--- for the editor's life.
ACTIONS['layout auto'] = function()
  lay_out('auto')
end

--- Whether the panels of the aineo tab the user sees show their gutter: that
--- of the aineo tab of the current tab page, else of the tab used last; what
--- the user chose or the settings say when there is none
--- (`aineo.entry.panel_numbers`).
---
---@return boolean
local function panel_numbers_on_screen()
  local tab = registry.tab_of_current_page() or registry.last_used_tab
  if tab and tab.is_bound() then
    return tab.homes.layout.panel_numbers()
  end
  return panel_numbers.current(settings.resolved())
end

--- What `:Aineo panel-numbers` does: shows the user's own line numbers, sign
--- column, fold column and status column in the panels of every aineo tab
--- whose tab page exists when the panels in the tab the user sees show none,
--- and takes them out when they show them, and records the choice for the
--- editor's life (`aineo.entry.panel_numbers`). Claude's window alone has
--- `:Aineo claude-numbers`.
ACTIONS['panel-numbers'] = function()
  local shown = not panel_numbers_on_screen()
  panel_numbers.choose(shown)
  for _, tab in ipairs(registry.tab_list) do
    if tab.is_bound() then
      tab.homes.layout.set_panel_numbers(shown)
    end
  end
end

--- What `:Aineo explorer column` does: turns the explorer column on or off in
--- every aineo tab, as `\E` does (`aineo.entry.explorer_column`'s `toggle()`).
ACTIONS['explorer column'] = explorer_column.toggle

--- What `:Aineo terminal share` does: shares the current buffer with Claude
--- when it is a shell terminal of an aineo tab, the terminal pane's or an
--- interactive shell of the run pane (`aineo.entry.shared_terminals`).
ACTIONS['terminal share'] = function()
  shared_terminals.share_current(registry.tab_list)
end

--- What `:Aineo terminal unshare` does: stops sharing the current buffer
--- with Claude when it is a shell terminal of an aineo tab.
ACTIONS['terminal unshare'] = function()
  shared_terminals.unshare_current(registry.tab_list)
end

--- What `S` does in a shell terminal of an aineo tab, through
--- `<Plug>(aineo-terminal-share-toggle)`: shares the current buffer with
--- Claude, or stops sharing it when it is shared.
function M.toggle_terminal_sharing()
  shared_terminals.toggle_current(registry.tab_list)
end

ACTIONS['tab new'] = function()
  reopening.reopen_folder_tabs()
  opening.open_new_tab()
end

ACTIONS['tab close'] = close_current_tab

for number = 1, 9 do
  ACTIONS['tab ' .. number] = function()
    jump_to_tab(number)
  end
end

--- Does what `:Aineo` does with `argument`, one of its arguments that runs an
--- action (`ACTIONS`), its words joined by a space (`pane agent`). Raises the
--- error the action raises.
---
---@param argument string
function M.act(argument)
  ACTIONS[argument]()
end

--- What Send does in Visual mode: sends the selection alone, in the tab the
--- selection is in (`aineo.entry.Tab`'s `send_selection()`). A selection in a
--- tab page that is not an aineo tab's is in no Input: Send says so, and the
--- cursor stays where it is.
function M.send_visual_selection()
  local tab = registry.tab_of_current_page()
  if tab then
    tab.send_selection()
    return
  end
  require('aineo.send').send_selection({
    input = one_tab.NO_INPUT_BUFFER,
    session = require('aineo.claude'),
  })
end

M.claim_in_current_tab = claim_in_current_tab
M.jump_to_tab = jump_to_tab

return M
