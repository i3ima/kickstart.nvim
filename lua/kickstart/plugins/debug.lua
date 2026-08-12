-- debug.lua
--
-- Shows how to use the DAP plugin to debug your code.
--
-- Primarily focused on configuring the debugger for Go, but can
-- be extended to other languages as well. That's why it's called
-- kickstart.nvim and not kitchen-sink.nvim ;)

vim.pack.add {
  'https://github.com/mfussenegger/nvim-dap',
  'https://github.com/rcarriga/nvim-dap-ui',
  'https://github.com/nvim-neotest/nvim-nio',
  'https://github.com/mason-org/mason.nvim',
  'https://github.com/jay-babu/mason-nvim-dap.nvim',
  'https://github.com/theHamsta/nvim-dap-virtual-text',
  'https://github.com/leoluz/nvim-dap-go',
}

-- Basic debugging keymaps, feel free to change to your liking!
--
-- NOTE: upstream puts the breakpoint mappings on `<leader>b` / `<leader>B`.
-- This config uses `<leader>b` as the [B]uffer chain, and a bare `<leader>b`
-- here shadowed it, so the debug mappings live under `<leader>d` ([D]ebug).
vim.keymap.set('n', '<F5>', function() require('dap').continue() end, { desc = 'Debug: Start/Continue' })
vim.keymap.set('n', '<F1>', function() require('dap').step_into() end, { desc = 'Debug: Step Into' })
vim.keymap.set('n', '<F2>', function() require('dap').step_over() end, { desc = 'Debug: Step Over' })
vim.keymap.set('n', '<F3>', function() require('dap').step_out() end, { desc = 'Debug: Step Out' })
vim.keymap.set('n', '<leader>db', function() require('dap').toggle_breakpoint() end, { desc = 'Debug: Toggle [B]reakpoint' })
vim.keymap.set('n', '<leader>dB', function() require('dap').set_breakpoint(vim.fn.input 'Breakpoint condition: ') end, { desc = 'Debug: Set [B]reakpoint' })
-- Toggle to see last session result. Without this, you can't see session output in case of unhandled exception.
vim.keymap.set('n', '<F7>', function() require('dapui').toggle() end, { desc = 'Debug: See last session result.' })
-- Was `<leader>cu`, defined in the rustaceanvim config that this config no longer has.
vim.keymap.set('n', '<leader>du', function() require('dapui').toggle() end, { desc = 'Debug: Toggle [U]I' })

local dap = require 'dap'
local dapui = require 'dapui'

require('mason-nvim-dap').setup {
  -- Makes a best effort to setup the various debuggers with
  -- reasonable debug configurations
  automatic_installation = true,

  -- You can provide additional configuration to the handlers,
  -- see mason-nvim-dap README for more information
  handlers = {},

  -- You'll need to check that you have the required things installed
  -- online, please don't ask me how to install them :)
  ensure_installed = {
    -- Update this to ensure that you have the debuggers for the langs you want
    'codelldb',
  },
}

-- Get the path to `codelldb` installed by Mason.nvim
--
-- NOTE: this used to call
--   require('mason-registry').get_package('codelldb'):get_install_path()
-- which mason 2.0 removed, so requiring this file threw. Mason installs
-- packages under a stable path, so derive it directly instead.
local codelldb_path = vim.fn.stdpath 'data' .. '/mason/packages/codelldb/extension'
local codelldb_bin = codelldb_path .. '/adapter/codelldb'

dap.adapters.codelldb = {
  type = 'server',
  port = '${port}',
  executable = {
    command = codelldb_bin,
    args = { '--port', '${port}' },
    -- On Windows you may have to uncomment this:
    -- detached = false,
  },
}

-- Function to extract executable name from build.zig
local function get_executable_name()
  local build_zig_path = vim.fn.getcwd() .. '/build.zig'
  local executable_name = nil

  -- Read the build.zig file
  local file = io.open(build_zig_path, 'r')
  if not file then
    vim.notify('Could not open build.zig', vim.log.levels.ERROR)
    return nil
  end

  local content = file:read '*all'
  file:close()

  -- Pattern to match .name = "<executable_name>"
  local name_pattern = '%.name%s*=%s*[\'"]([%w_%-/%.]+)[\'"]'

  -- Search for the pattern
  executable_name = content:match(name_pattern)

  if not executable_name then
    vim.notify('Could not find executable name in build.zig', vim.log.levels.ERROR)
    return nil
  end

  return executable_name
end

dap.configurations.zig = {
  {
    name = 'Launch',
    type = 'codelldb',
    request = 'launch',

    program = function()
      -- Extract the executable name
      local exe_name = get_executable_name()
      if not exe_name then return nil end

      -- Compile your Zig program before debugging
      vim.fn.jobstart('zig build', { stdout_buffered = true, stderr_buffered = true })

      -- Construct the path to the executable
      local exe_path = vim.fn.getcwd() .. '/zig-out/bin/' .. exe_name
      return exe_path
    end,
    cwd = '${workspaceFolder}',
    stopOnEntry = false,
    args = function()
      local input = vim.fn.input 'Arguments: '
      return vim.split(input, ' ', { trimempty = true })
    end,
    runInTerminal = false,
  },
}

-- Rust, through the same codelldb adapter. Replaces the `:RustLsp debuggables`
-- and `:RustLsp debug` entry points that rustaceanvim used to provide.
dap.configurations.rust = {
  {
    name = 'Launch',
    type = 'codelldb',
    request = 'launch',
    program = function() return vim.fn.input('Path to executable: ', vim.fn.getcwd() .. '/target/debug/', 'file') end,
    cwd = '${workspaceFolder}',
    stopOnEntry = false,
    args = function()
      local input = vim.fn.input 'Arguments: '
      return vim.split(input, ' ', { trimempty = true })
    end,
  },
}

-- Inline virtual text showing variable values while stepping
require('nvim-dap-virtual-text').setup {}

-- Dap UI setup
-- For more information, see |:help nvim-dap-ui|
---@diagnostic disable-next-line: missing-fields
dapui.setup {
  -- Set icons to characters that are more likely to work in every terminal.
  --    Feel free to remove or use ones that you like more! :)
  --    Don't feel like these are good choices.
  icons = { expanded = '▾', collapsed = '▸', current_frame = '*' },
  ---@diagnostic disable-next-line: missing-fields
  controls = {
    icons = {
      pause = '⏸',
      play = '▶',
      step_into = '⏎',
      step_over = '⏭',
      step_out = '⏮',
      step_back = 'b',
      run_last = '▶▶',
      terminate = '⏹',
      disconnect = '⏏',
    },
  },
}

-- Change breakpoint icons
-- vim.api.nvim_set_hl(0, 'DapBreak', { fg = '#e51400' })
-- vim.api.nvim_set_hl(0, 'DapStop', { fg = '#ffcc00' })
-- local breakpoint_icons = vim.g.have_nerd_font
--     and { Breakpoint = '', BreakpointCondition = '', BreakpointRejected = '', LogPoint = '', Stopped = '' }
--   or { Breakpoint = '●', BreakpointCondition = '⊜', BreakpointRejected = '⊘', LogPoint = '◆', Stopped = '⭔' }
-- for type, icon in pairs(breakpoint_icons) do
--   local tp = 'Dap' .. type
--   local hl = (type == 'Stopped') and 'DapStop' or 'DapBreak'
--   vim.fn.sign_define(tp, { text = icon, texthl = hl, numhl = hl })
-- end

dap.listeners.after.event_initialized['dapui_config'] = dapui.open
dap.listeners.before.event_terminated['dapui_config'] = dapui.close
dap.listeners.before.event_exited['dapui_config'] = dapui.close

-- Install golang specific config
require('dap-go').setup {
  delve = {
    -- On Windows delve must be run attached or it crashes.
    -- See https://github.com/leoluz/nvim-dap-go/blob/main/README.md#configuring
    detached = vim.fn.has 'win32' == 0,
  },
}
