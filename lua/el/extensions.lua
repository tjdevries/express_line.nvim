local modes = require("el.data").modes
local mode_highlights = require("el.data").mode_highlights
local sections = require("el.sections")

local extensions = {}

local git_insertions = vim.regex([[\(\d\+\)\( insertions\)\@=]])
local git_changed = vim.regex([[\(\d\+\)\( file changed\)\@=]])
local git_deletions = vim.regex([[\(\d\+\)\( deletions\)\@=]])

local parse_shortstat_output = function(s)
  local result = {}

  local insert = { git_insertions:match_str(s) }
  if #insert > 0 then
    table.insert(result, string.format("+%s", string.sub(s, insert[1] + 1, insert[2])))
  end

  local changed = { git_changed:match_str(s) }
  if #changed > 0 then
    table.insert(result, string.format("~%s", string.sub(s, changed[1] + 1, changed[2])))
  end

  local delete = { git_deletions:match_str(s) }
  if #delete > 0 then
    table.insert(result, string.format("-%s", string.sub(s, delete[1] + 1, delete[2])))
  end

  if #result == 0 then
    return nil
  end

  return string.format("[%s]", table.concat(result, ", "))
end

extensions.git_changes = function(_, buffer)
  if vim.bo[buffer.bufnr].bufhidden ~= "" or vim.bo[buffer.bufnr].buftype == "nofile" then
    return
  end

  if vim.fn.filereadable(buffer.name) ~= 1 then
    return
  end

  local obj = vim
    .system({ "git", "diff", "--shortstat", buffer.name }, { cwd = vim.fn.fnamemodify(buffer.name, ":h"), text = true })
    :wait()

  if obj.code == 0 and obj.stdout and #obj.stdout > 0 then
    local ok, result = pcall(parse_shortstat_output, vim.trim(obj.stdout))
    if ok then
      return result
    end
  end
end

extensions.git_branch = function(_, buffer)
  local obj = vim
    .system({ "git", "branch", "--show-current" }, { cwd = vim.fn.fnamemodify(buffer.name, ":h"), text = true })
    :wait()

  if obj.code == 0 and obj.stdout and #obj.stdout > 0 then
    return vim.trim(obj.stdout)
  end
end

local mode_dispatch = setmetatable({}, {
  __index = function(parent, format_string)
    local dispatcher = setmetatable({}, {
      __index = function(child, k)
        local higroup = mode_highlights[k]
        local inactive_higroup = higroup .. "Inactive"

        local display_name = modes[k][1]
        local contents = string.format(format_string, display_name)
        local highlighter = sections.gen_one_highlight(contents)

        local val = function(window, buffer)
          return highlighter(window, buffer, (window.is_active and higroup) or inactive_higroup)
        end

        rawset(child, k, val)
        return val
      end,
    })

    rawset(parent, format_string, dispatcher)
    return dispatcher
  end,
})

extensions.gen_mode = function(opts)
  opts = opts or {}

  local format_string = opts.format_string or "[%s]"

  return function(window, buffer)
    local mode = vim.api.nvim_get_mode().mode
    return mode_dispatch[format_string][mode](window, buffer)
  end
end

extensions.mode = extensions.gen_mode()

extensions.file_icon = function(_, buffer)
  local ok, icon = pcall(function()
    return require("nvim-web-devicons").get_icon(buffer.name, buffer.extension, { default = true })
  end)
  return ok and icon or ""
end

extensions.git_icon = function(_, buffer)
  local ok, icon = pcall(function()
    return require("nvim-web-devicons").get_icon(".gitattributes")
  end)
  return ok and icon or ""
end

return extensions
