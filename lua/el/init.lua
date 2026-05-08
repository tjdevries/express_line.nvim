local builtin = require("el.builtin")
local extensions = require("el.extensions")
local log = require("el.log")
local meta = require("el.meta")
local processor = require("el.processor")
local sections = require("el.sections")
local subscribe = require("el.subscribe")

---@class el.Item
--- Is a function that takes (window, buffer) -> string

local el = {}

---@tag el
---@brief [[
--- el (short for `express_line`) is a Lua statusline that I have been
--- exploring making for awhile. Somewhat recently, I have decided to try and make this
--- plugin a bit better. I hope you enjoy it.
---
--- - tjdevries
---
--- General Information
---
--- Types of items:
--- 0. string
--- 1. function that returns a string
---     - built-in statusline items
---     - literal strings to display
--- 2. function that returns a function
---     - will be called every time (so should be somewhat fast)
--- 3. Returns a coroutine
---     - calls something that might take short amount of time.
--- 4. Returns a variable reference
---     - gets updated via timer / autocmds / other
---     - for example, running git status and saving the result to a var
---
--- I'm targeting to have the following be true.
---
--- Anytime you see a function with `make_` at the beginning of it's name,
--- you can expect that function to create a function that returns an item.
---
--- In other words, you always need to pass in the result of a `make_` function,
--- not the `make_` function itself to the generator. Examples include things like
--- |el.diagnostic.make_buffer|, which creates a function that returns an item.
---
---@brief ]]

-- Unlikely, but good reminders:
--  tabline (shout out to @KD)

local get_new_windows_table = function()
  return setmetatable({}, {
    __index = function(self, win_id)
      local val = setmetatable({}, {
        __index = function(win_table, bufnr)
          log.debug("Generating statusline for:", win_id, bufnr)

          if not el.statusline_generator then
            log.debug("No statusline_generator for now")
            return function()
              return ""
            end
          end

          -- Gather up functions to use when evaluating statusline
          local window = meta.Window:new(win_id)
          local buffer = meta.Buffer:new(bufnr)
          local items = vim.iter(el.statusline_generator(window, buffer)):flatten():totable()

          local p = processor.new(items, window, buffer)

          rawset(win_table, bufnr, p)
          return p
        end,
      })

      rawset(self, win_id, val)
      return val
    end,
  })
end

el._window_status_lines = get_new_windows_table()

el.reset_windows = function()
  subscribe._reload()

  el._window_status_lines = get_new_windows_table()
end

el.regenerate = function(win_id, bufnr)
  if not win_id or win_id == 0 then
    win_id = vim.api.nvim_get_current_win()
  end

  if not bufnr then
    -- Clear everything for the window
    el._window_status_lines[win_id] = nil
    return
  end

  if bufnr == 0 then
    bufnr = vim.api.nvim_win_get_buf(win_id)
  end
  el._window_status_lines[win_id][bufnr] = nil
end

local default_statusline_generator = function(--[[ win_id ]])
  return {
    extensions.mode,
    sections.split,
    builtin.file,
    sections.collapse_builtin({
      " ",
      builtin.modified_flag,
    }),
    sections.split,
    function(window, buffer)
      return require("el.plugins.lsp_status").segment(window, buffer)
    end,
    function(window, buffer)
      return require("el.plugins.lsp_status").current_function(window, buffer)
    end,
    subscribe.buf_autocmd("el_git_status", "BufWritePost", function(window, buffer)
      return extensions.git_changes(window, buffer)
    end),
    "[",
    builtin.line,
    " : ",
    builtin.column,
    "]",
    sections.collapse_builtin({
      "[",
      builtin.help_list,
      builtin.readonly_list,
      "]",
    }),
    builtin.filetype,
  }
end

el.run = function(win_id)
  if not vim.api.nvim_win_is_valid(win_id) then
    return
  end

  local bufnr = vim.api.nvim_win_get_buf(win_id)

  return el._window_status_lines[win_id][bufnr]()
end

--- Default setup function
---@param opts table: el configuration table. Use key `generator` to pass a new statusline generator
el.setup = function(opts)
  opts = opts or {}

  local generator = opts.generator or default_statusline_generator
  vim.validate("generator", generator, "function")

  -- TODO: In the future, probably want some easier ways to give users to regenerate their statusline based on some
  -- events. For now, they can write their own autocmds or just call `require('el').regenerate(win_id, bufnr)`
  local regenerate_autocmds = opts.regenerate_autocmds or {}

  el.statusline_generator = generator
  el.reset_windows()

  local group = vim.api.nvim_create_augroup("ExpressLineAutoSetup", { clear = true })

  vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter" }, {
    group = group,
    pattern = "*",
    callback = function()
      vim.wo.statusline = string.format([[%%!luaeval('require("el").run(%s)')]], vim.api.nvim_get_current_win())
    end,
  })

  for _, event in ipairs(regenerate_autocmds) do
    vim.api.nvim_create_autocmd(event, {
      group = group,
      pattern = "*",
      callback = function()
        require("el").regenerate(vim.api.nvim_get_current_win())
      end,
    })
  end

  vim.api.nvim_exec_autocmds("BufWinEnter", {})
end

return el
