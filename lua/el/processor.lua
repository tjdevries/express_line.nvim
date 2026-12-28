local meta = require('el.meta')

local processor = {}

function processor.new(items, window, buffer)
  local win_id = window.win_id
  local bufnr = buffer.bufnr

  -- Pre-compile a compact evaluation plan once per (win_id, bufnr):
  -- adjacent static strings and unsupported items (which resolve to '')
  -- coalesce into single static slots so redraws only evaluate dynamic functions.
  local out = {}
  local dyn_slots = {}
  local dyn_fns = {}
  local plan_len = 0
  local dyn_count = 0
  local static_buf = nil
  local static_n = 0

  for i = 1, #items do
    local v = items[i]
    local tv = type(v)
    if tv == 'string' then
      if #v > 0 then
        if not static_buf then
          static_buf = { v }
          static_n = 1
        else
          static_n = static_n + 1
          static_buf[static_n] = v
        end
      end
    elseif tv == 'function' then
      if static_n > 0 then
        plan_len = plan_len + 1
        out[plan_len] = static_n == 1 and static_buf[1] or table.concat(static_buf, '', 1, static_n)
        static_buf = nil
        static_n = 0
      end
      plan_len = plan_len + 1
      out[plan_len] = ''
      dyn_count = dyn_count + 1
      dyn_slots[dyn_count] = plan_len
      dyn_fns[dyn_count] = v
    end
  end

  if static_n > 0 then
    plan_len = plan_len + 1
    out[plan_len] = static_n == 1 and static_buf[1] or table.concat(static_buf, '', 1, static_n)
  end

  local nvim_win_is_valid = vim.api.nvim_win_is_valid

  if dyn_count == 0 then
    local static_result = plan_len == 0 and '' or out[1]
    return function()
      if not nvim_win_is_valid(win_id) then
        return
      end

      return static_result
    end
  end

  local Buffer = meta.Buffer
  local tconcat = table.concat

  return function()
    if not nvim_win_is_valid(win_id) then
      return
    end

    -- Gather up buffer info:
    local buf = Buffer:new(bufnr)

    local waiting = nil
    local waiting_n = 0
    local effects = nil
    local has_nil = false

    for d = 1, dyn_count do
      local slot = dyn_slots[d]
      local ok, result, effect = pcall(dyn_fns[d], window, buf)

      if not ok then
        out[slot] = ''
      elseif type(result) == 'thread' then
        out[slot] = nil
        waiting_n = waiting_n + 1
        if not waiting then
          waiting = {}
        end
        waiting[waiting_n] = {
          index = slot,
          thread = result,
          effect = effect,
        }
      else
        out[slot] = result
        if result == nil then
          has_nil = true
        end
        if effect then
          if not effects then
            effects = {}
          end
          effects[slot] = effect
        end
      end
    end

    if waiting_n > 0 then
      local completed = 0
      local start = os.time()
      while start + 2 > os.time() do
        if waiting_n == completed then
          break
        end

        for i = 1, waiting_n do
          local wait_val = waiting[i]

          if wait_val ~= nil then
            local index, thread = wait_val.index, wait_val.thread
            local _, res = coroutine.resume(thread, window, buf)

            if coroutine.status(thread) == 'dead' then
              out[index] = res
              if res == nil then
                has_nil = true
              end

              -- Remove
              completed = completed + 1
              waiting[i] = nil
            end
          end
        end
      end

      if completed < waiting_n then
        has_nil = true
      end
    end

    if not effects and not has_nil then
      return tconcat(out, '', 1, plan_len)
    end

    -- Filter out nil values and do fast concat
    local final = {}
    local final_n = 0
    for k = 1, plan_len do
      local v = out[k]
      if v == nil then
        break
      end

      if effects and effects[k] then
        v = effects[k](v)
      end

      if v ~= nil then
        final_n = final_n + 1
        final[final_n] = v
      end
    end

    return tconcat(final, '', 1, final_n)
  end
end

processor.resolve = function(value, window, buffer)
  if type(value) == 'string' then
    return true, value
  elseif type(value) == 'function' then
    return pcall(value, window, buffer)
  else
    -- error("Unsupported type")
    return false
  end
end

return processor
