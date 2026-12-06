--- The body of aineo's composition root, `require('aineo.entry')`: what
--- `:Aineo`, its `<Plug>` mappings and the autostart do, which
--- `plugin/aineo.lua` registers and calls here once a command, a mapping or
--- the autostart first needs it.
---
--- One tab of aineo (`tab.lua`'s `make_tab()`) is a Claude Code session with
--- the layout, Report, Input and changes pane that follow it, in a tab page.
--- The first tab is made of the homes the modules themselves are, and every
--- tab after it of the copies each home's `new()` makes (`opening.lua`). What
--- an action does it does to a tab (`opening.lua`'s `acting_tab()`), and what
--- the editor shares — the folder (`places.lua`), the tabs (`registry.lua`),
--- the list of running editors (`editors.lua`), the report home's router
--- (`routing.lua`) — is held once, in this home.
---
--- Loading it loads no other home: each is required when an action first
--- needs it. The home keeps the editor's tabs for the editor's life; loading
--- aineo's modules again (clearing `package.loaded`) is not supported.

local actions = require('aineo.entry.actions')
local errors = require('aineo.entry.errors')
local explaining = require('aineo.entry.explaining')
local explorer_column = require('aineo.entry.explorer_column')
local office_authoring = require('aineo.entry.office_authoring')
local office_check = require('aineo.entry.office_check')
local office_host = require('aineo.entry.office_host')
local office_locator = require('aineo.entry.office_locator')
local office_pack_choice = require('aineo.entry.office_pack_choice')
local places = require('aineo.entry.places')
local settings = require('aineo.entry.settings')
local reopening = require('aineo.entry.reopening')
local test_writing = require('aineo.entry.test_writing')
local walkthrough_moves = require('aineo.entry.walkthrough_moves')
local walkthrough_record = require('aineo.entry.walkthrough_record')

local M = {}

M.act = actions.act
M.send_visual_selection = actions.send_visual_selection
M.claim_in_current_tab = actions.claim_in_current_tab
M.preview_office = actions.preview_office
M.apply_explorer_column_setting = explorer_column.apply
M.reset_office = actions.reset_office
M.jump_to_tab = actions.jump_to_tab
M.running_sessions_here = places.running_sessions_here
M.forgo_tab_reopening = reopening.forgo_tab_reopening
M.tell_error = errors.tell_error
M.check_office_pack = office_check.check
M.office_pack_names = office_check.pack_names
M.show_office_states = office_authoring.show_states
M.start_office_pack = office_authoring.start_pack
M.choose_office_pack = office_pack_choice.choose_or_tell
M.office_host = office_host.host
M.find_office = office_locator.find
M.office_settings = settings.office_settings
M.explain = explaining.explain
M.explain_selection = explaining.explain_selection
M.clear_explanations = explaining.clear_explanations
M.jump_to_explanation = explaining.jump
M.mark_issues = explaining.mark_issues
M.mark_issues_selection = explaining.mark_issues_selection
M.propose_fix = explaining.propose_fix
M.accept_fix = explaining.accept_fix
M.reject_fix = explaining.reject_fix
M.toggle_fix_diff = explaining.toggle_fix_diff
M.write = explaining.write
M.write_selection = explaining.write_selection
M.accept_all_written = explaining.accept_all_written
M.reject_all_written = explaining.reject_all_written
M.jump_to_written = explaining.jump_to_written
M.write_tests = test_writing.write_tests
M.write_tests_selection = test_writing.write_tests_selection
M.write_implementation = test_writing.write_implementation
M.write_implementation_selection = test_writing.write_implementation_selection
M.toggle_test_window = test_writing.toggle_test_window
M.correct_test_file = test_writing.correct_test_file
M.next_test_file = test_writing.next_test_file
M.refine_written = test_writing.refine_written
M.walk = walkthrough_moves.walk_in_current_tab
M.walk_record = walkthrough_record.ask_in_current_tab
M.toggle_terminal_sharing = actions.toggle_terminal_sharing

return M
