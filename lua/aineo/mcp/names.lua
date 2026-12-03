--- The names the editor's side of the report server and the relay share.

local M = {}

--- The name Claude Code knows aineo's server by.
M.SERVER_NAME = 'aineo'

--- The name of the server's report tool.
M.REPORT_TOOL = 'report'

--- The name of the server's tool that announces a worktree or a branch an
--- agent created for new work.
M.ANNOUNCE_TOOL = 'announce_work'

--- The name of the server's tool that starts a command in the run pane.
M.RUN_TOOL = 'run'

--- The name of the server's tool that reads what a process of the run pane
--- printed.
M.RUN_OUTPUT_TOOL = 'run_output'

--- The name of the server's tool that stops a process of the run pane.
M.RUN_STOP_TOOL = 'run_stop'

--- The name of the server's tool that reads a terminal the user shared.
M.TERMINAL_OUTPUT_TOOL = 'terminal_output'

--- The name of the server's tool that lists the editor's open buffers.
M.BUFFERS_TOOL = 'buffers'

--- The name of the server's tool that reads one of the editor's open
--- buffers.
M.BUFFER_READ_TOOL = 'buffer_read'

--- The name of the server's tool that tells aineo how a project lays out
--- its tests.
M.TEST_LAYOUT_TOOL = 'test_layout'

--- The name of the server's tool that shows one step of a code walkthrough.
M.WALKTHROUGH_TOOL = 'walkthrough_step'

--- The name of the server's tool that gives the plan of a code walkthrough
--- to the pane that shows it.
M.WALKTHROUGH_PLAN_TOOL = 'walkthrough_plan'

--- The environment variable that tells the relay which editor to deliver to.
M.EDITOR_ADDRESS_VARIABLE = 'AINEO_EDITOR_ADDRESS'

--- The environment variable that tells the relay, set to `0`, that the user
--- turned reading buffers off (`mcp.read_buffers`): the buffer tools are
--- then neither listed nor taken.
M.READ_BUFFERS_VARIABLE = 'AINEO_READ_BUFFERS'

--- The environment variable that tells the relay the token of the start of
--- Claude Code it serves.
M.START_TOKEN_VARIABLE = 'AINEO_START_TOKEN'

--- The environment variable in which Claude Code tells its MCP servers the
--- session it started on.
M.SESSION_VARIABLE = 'CLAUDE_CODE_SESSION_ID'

return M
