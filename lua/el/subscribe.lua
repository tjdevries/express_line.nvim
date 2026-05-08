local helper = require("el.helper")
local log = require("el.log")
local meta = require("el.meta")

-- TODO:
-- Should not error when the variable doesn't exist
-- Options to not get called for hidden files / etc.

local subscribe = {}

local _current_subscriptions = {}

subscribe._reload = function()
  vim.api.nvim_create_augroup("ElBufSubscriptions", { clear = true })
  vim.api.nvim_create_augroup("ElUserSubscriptions", { clear = true })

  subscribe._buf_subscriptions = setmetatable({}, {
    __index = function(t, k)
      rawset(t, k, {})
      return rawget(t, k)
    end,
  })

  subscribe._user_subscriptions = setmetatable({}, {
    __index = function(t, k)
      rawset(t, k, {})
      return rawget(t, k)
    end,
  })
end

if not subscribe._buf_subscriptions or not subscribe._user_subscriptions then
  subscribe._reload()
end

local _current_callbacks = {}

--[[

table.insert(el_segment, subsribe.buf_autocmd(
  -- Sets b:el_git_status to the result
  "el_git_status",
  -- Events to fire on
  "BufWritePost",
  -- Function to run
  function(window, buffer)
    return extensions.git_changes(window, buffer)
  end
))


--]]

--- Subscribe to a buffer autocmd with a lua callback.
--
--@param identifier String: name of the variable we'll save to b:
--@param au_events String: The events to subscribe to
--@param callback Callable: A function that takes the (_, Buffer) style callback and returns a value
subscribe.buf_autocmd = function(identifier, au_events, callback)
  return function(_, buffer)
    if subscribe._buf_subscriptions[buffer.bufnr][identifier] == nil then
      log.debug("Generating callback for", identifier, buffer.bufnr)

      vim.api.nvim_create_autocmd(vim.split(au_events, ",", { trimempty = true }), {
        group = "ElBufSubscriptions",
        buffer = buffer.bufnr,
        callback = function()
          subscribe._process_buf_callback(buffer.bufnr, identifier)
        end,
      })

      subscribe._buf_subscriptions[buffer.bufnr][identifier] = callback

      vim.api.nvim_buf_set_var(buffer.bufnr, identifier, callback(nil, buffer) or "")
    end

    -- nvim_buf_get_var shouldn't return nil, because we set the buffer var to '' if callback returns nil
    -- we reset subscription here when nil is returned, see issue #40
    -- new subscription will be setup next time buf_autocmd is called
    local res = helper.nvim_buf_get_var(buffer.bufnr, identifier)
    if not res then
      subscribe._buf_subscriptions[buffer.bufnr][identifier] = nil
    end
    return res
  end
end

--- Subscribe to user autocmd.
---<pre>
--- subscribe.user_autocmd(
---     'el_git_hunks', 'GitGutter',
---     function(window, buffer)
---         return
---     end
--- )
---</pre>
subscribe.user_autocmd = function(identifier, au_events, callback)
  return function(_, buffer)
    if subscribe._user_subscriptions[buffer.bufnr][identifier] == nil then
      log.debug("Generating user callback for", identifier, buffer.bufnr)

      vim.api.nvim_create_autocmd("User", {
        group = "ElUserSubscriptions",
        pattern = au_events,
        callback = function()
          subscribe._process_user_callback(buffer.bufnr, identifier)
        end,
      })

      subscribe._user_subscriptions[buffer.bufnr][identifier] = callback

      vim.api.nvim_buf_set_var(buffer.bufnr, identifier, callback(nil, buffer) or "")
    end

    return helper.nvim_buf_get_var(buffer.bufnr, identifier)
  end
end

subscribe._process_buf_callback = function(bufnr, identifier)
  local cb = subscribe._buf_subscriptions[bufnr][identifier]
  if cb == nil then
    -- TODO: Figure out how this can happen.
    return
  end

  local res = cb(nil, meta.Buffer:new(bufnr))
  local ok, msg = pcall(vim.api.nvim_buf_set_var, bufnr, identifier, res or "")

  if not ok then
    log.debug(msg, res, bufnr, identifier)
  end
end

subscribe._process_user_callback = function(bufnr, identifier)
  local cb = subscribe._user_subscriptions[bufnr][identifier]
  if cb == nil then
    -- TODO: Figure out how this can happen.
    return
  end

  local res = cb(nil, meta.Buffer:new(bufnr))
  local ok, msg = pcall(vim.api.nvim_buf_set_var, bufnr, identifier, res or "")

  if not ok then
    log.debug(msg, res, bufnr, identifier)
  end
end

return subscribe
