local log = {}

local levels = {
  trace = vim.log.levels.TRACE,
  debug = vim.log.levels.DEBUG,
  info = vim.log.levels.INFO,
  warn = vim.log.levels.WARN,
  error = vim.log.levels.ERROR,
}

local current_level = vim.log.levels.WARN

for name, level in pairs(levels) do
  log[name] = function(...)
    if level >= current_level then
      local args = { ... }
      local parts = {}
      for _, v in ipairs(args) do
        table.insert(parts, type(v) == "string" and v or vim.inspect(v))
      end
      vim.notify(string.format("[el] %s", table.concat(parts, " ")), level)
    end
  end
end

--- Set the log level
---@param level string: One of "trace", "debug", "info", "warn", "error"
function log.set_level(level)
  current_level = levels[level] or vim.log.levels.WARN
end

return log
