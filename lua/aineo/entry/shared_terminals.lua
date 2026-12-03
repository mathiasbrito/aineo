--- Which shell terminals of a tab the user shared with Claude: the shell of
--- the terminal pane (`\pt`, `aineo.shell`) and the interactive shells of the
--- run pane (`\X`, `aineo.run`). A terminal starts unshared, and its sharing
--- lasts as long as its buffer; nothing of it is kept anywhere else. Claude
--- Code's own terminal is never one of them.

local M = {}

--- The buffer variable that says a terminal is shared with Claude.
local SHARED = 'aineo_shared_with_claude'

--- What the terminal pane's shell is called among a tab's terminals.
local TERMINAL_PANE_NAME = 'terminal'

--- What the run pane's first interactive shell is called among a tab's
--- terminals; the next ones are `shell-2`, `shell-3` and so on.
local RUN_SHELL_NAME = 'shell'

--- A shell terminal of a tab.
---@class aineo.entry.SharedTerminal
---@field name string what the read tools call it: `terminal`, `shell`, `shell-2`…
---@field buffer integer its terminal buffer
---@field state string `running`, or `exited <status>`
---@field is_shared boolean whether the user shared it with Claude

--- What the terminals of a tab are read from.
---@class aineo.entry.SharedTerminalsTab
---@field homes { shell: aineo.shell.Home, run: aineo.run.Home }

--- The winbar item that draws `shared with Claude` for a terminal shared
--- with Claude, and nothing for any other buffer: a single `%{}` item, read
--- for the buffer the window shows.
local BADGE = ("%%{get(b:, '%s', v:false) ? 'shared with Claude' : ''}"):format(SHARED)

--- What the run pane's winbar (`aineo.run`'s `WINBAR`) is followed by, so
--- that the window of a shared interactive shell says so after its title,
--- ` — shared with Claude`: the badge in a group (`%(`, `%)`) that Neovim
--- leaves out whole when the badge is empty, so that the dash shows only with
--- it. A space a `%{}` item begins with after another item is dropped, so the
--- dash is no part of the badge.
M.BADGE_AFTER_TITLE = '%( — ' .. BADGE .. '%)'

--- What `:Aineo terminal share` and the others tell the user, as a warning,
--- when the current buffer is no shell terminal of an aineo tab.
local NOT_A_SHELL = 'aineo: only the shell of the terminal pane and the run pane’s'
  .. ' interactive shells can be shared with Claude'

--- Draws the badge in each window that shows the shared terminal `buffer`
--- and draws no winbar of its own, as the terminal pane's window draws none:
--- the window's own value for the buffer, as `:setlocal` sets it, which
--- Neovim gives the buffer again in whatever window shows it later, and no
--- other buffer gets. A window of the run pane draws the badge after its
--- title already (`M.BADGE_AFTER_TITLE`).
---
---@param buffer integer
local function draw_badge(buffer)
  for _, window in ipairs(vim.fn.win_findbuf(buffer)) do
    if vim.wo[window].winbar == '' then
      vim.wo[window][0].winbar = BADGE
    end
  end
end

--- Takes the badge out of each window that shows `buffer`, as
--- `draw_badge()` drew it: the window's winbar is the global one again.
---
---@param buffer integer
local function erase_badge(buffer)
  for _, window in ipairs(vim.fn.win_findbuf(buffer)) do
    if vim.wo[window].winbar == BADGE then
      vim.api.nvim_win_call(window, function()
        vim.cmd('setlocal winbar<')
      end)
    end
  end
end

--- Shares the terminal `buffer` with Claude: the read tools read it from now
--- on, for as long as the buffer lives, and each window that shows it says
--- so in its winbar, now and whenever it is shown again (`draw_badge()`).
---
---@param buffer integer
function M.share(buffer)
  vim.b[buffer][SHARED] = true
  draw_badge(buffer)
  vim.cmd.redrawstatus({ bang = true })
end

--- Stops sharing the terminal `buffer` with Claude: the read tools refuse
--- it again, and no window shows the badge any more (`erase_badge()`).
---
---@param buffer integer
function M.unshare(buffer)
  vim.b[buffer][SHARED] = nil
  erase_badge(buffer)
  vim.cmd.redrawstatus({ bang = true })
end

--- Whether the user shared the terminal `buffer` with Claude.
---
---@param buffer integer
---@return boolean
function M.is_shared(buffer)
  return vim.api.nvim_buf_is_valid(buffer) and vim.b[buffer][SHARED] == true
end

--- The shell terminals of `tab`, each named: the terminal pane's shell
--- first, `terminal`, while it runs, then the interactive shells of the run
--- pane, the oldest first, `shell`, `shell-2` and so on; a command the run
--- pane runs is none of them.
---
---@param tab aineo.entry.SharedTerminalsTab
---@return aineo.entry.SharedTerminal[]
function M.of_tab(tab)
  local terminals = {}
  local pane_shell = tab.homes.shell.shell_buffer()
  if pane_shell then
    table.insert(terminals, {
      name = TERMINAL_PANE_NAME,
      buffer = pane_shell,
      state = 'running',
      is_shared = M.is_shared(pane_shell),
    })
  end
  local count = 0
  for _, entry in ipairs(tab.homes.run.entries()) do
    if entry.is_interactive_shell then
      count = count + 1
      table.insert(terminals, {
        name = count == 1 and RUN_SHELL_NAME or ('%s-%d'):format(RUN_SHELL_NAME, count),
        buffer = entry.buffer,
        state = entry.status and ('exited %d'):format(entry.status) or 'running',
        is_shared = M.is_shared(entry.buffer),
      })
    end
  end
  return terminals
end

--- The current buffer when it is a shell terminal of one of `tabs`, the
--- editor's aineo tabs; nil otherwise.
---
---@param tabs aineo.entry.SharedTerminalsTab[]
---@return integer?
local function current_shell_terminal(tabs)
  local buffer = vim.api.nvim_get_current_buf()
  for _, tab in ipairs(tabs) do
    for _, terminal in ipairs(M.of_tab(tab)) do
      if terminal.buffer == buffer then
        return buffer
      end
    end
  end
  return nil
end

--- Does `act` with the current buffer when it is a shell terminal of one of
--- `tabs` (`current_shell_terminal()`), and otherwise tells the user, as a
--- warning, which terminals can be shared, doing nothing.
---
---@param tabs aineo.entry.SharedTerminalsTab[]
---@param act fun(buffer: integer)
local function act_on_current(tabs, act)
  local buffer = current_shell_terminal(tabs)
  if not buffer then
    vim.notify(NOT_A_SHELL, vim.log.levels.WARN)
    return
  end
  act(buffer)
end

--- What `:Aineo terminal share` does: shares the current buffer with Claude
--- when it is a shell terminal of one of `tabs` (`M.share()`).
---
---@param tabs aineo.entry.SharedTerminalsTab[]
function M.share_current(tabs)
  act_on_current(tabs, M.share)
end

--- What `:Aineo terminal unshare` does: stops sharing the current buffer
--- when it is a shell terminal of one of `tabs` (`M.unshare()`).
---
---@param tabs aineo.entry.SharedTerminalsTab[]
function M.unshare_current(tabs)
  act_on_current(tabs, M.unshare)
end

--- What `S` does in a shell terminal (`<Plug>(aineo-terminal-share-toggle)`):
--- shares the current buffer when it is not shared, and stops sharing it
--- when it is, when it is a shell terminal of one of `tabs`.
---
---@param tabs aineo.entry.SharedTerminalsTab[]
function M.toggle_current(tabs)
  act_on_current(tabs, function(buffer)
    if M.is_shared(buffer) then
      M.unshare(buffer)
    else
      M.share(buffer)
    end
  end)
end

--- The key, in Normal mode, that shares the shell terminal `buffer` and
--- stops sharing it, through `<Plug>(aineo-terminal-share-toggle)`: mapped in
--- that buffer alone, as each shell terminal starts.
---
---@param buffer integer
function M.offer_sharing(buffer)
  vim.keymap.set('n', 'S', '<Plug>(aineo-terminal-share-toggle)', {
    buffer = buffer,
    desc = 'aineo: share this terminal with Claude, or stop sharing it',
  })
end

return M
