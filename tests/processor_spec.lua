local meta = require("el.meta")
local processor = require("el.processor")
local eq = assert.are.same

describe("el.processor", function()
  local win_id = vim.api.nvim_get_current_win()
  local bufnr = vim.api.nvim_get_current_buf()
  local window = meta.Window:new(win_id)
  local buffer = meta.Buffer:new(bufnr)

  it("coalesces adjacent static strings and empty items", function()
    local render = processor.new({ "[", "%l", " : ", "%c", "]", "", "%y" }, window, buffer)
    eq("[%l : %c]%y", render())
  end)

  it("handles empty item lists", function()
    local render = processor.new({}, window, buffer)
    eq("", render())
  end)

  it("returns nil when window is invalid for both static and dynamic plans", function()
    local bad_win = meta.Window:new(999999)
    local static_render = processor.new({ "static" }, bad_win, buffer)
    local dyn_render = processor.new({
      "pre",
      function()
        return "dyn"
      end,
    }, bad_win, buffer)
    assert.is_nil(static_render())
    assert.is_nil(dyn_render())
  end)

  it("evaluates mixed static, dynamic, and unsupported items in order", function()
    local counter = 0
    local render = processor.new({
      "[",
      42,
      true,
      function(_, _)
        counter = counter + 1
        return tostring(counter)
      end,
      "]",
      " ",
      "%l",
    }, window, buffer)
    eq("[1] %l", render())
    eq("[2] %l", render())
  end)

  it("replaces erroring dynamic items with empty string and continues", function()
    local render = processor.new({
      "A",
      function()
        error("boom")
      end,
      "B",
    }, window, buffer)
    eq("AB", render())
  end)

  it("truncates output at first nil dynamic item while still running later items", function()
    local ran_after = 0
    local render = processor.new({
      "A",
      "B",
      function()
        return nil
      end,
      function()
        ran_after = ran_after + 1
        return "C"
      end,
      "D",
    }, window, buffer)
    eq("AB", render())
    eq(1, ran_after)
  end)

  it("refreshes buffer metadata across calls", function()
    vim.api.nvim_buf_set_name(bufnr, "first_name.lua")
    local render = processor.new({
      function(_, buf)
        return vim.fn.fnamemodify(buf.name, ":t")
      end,
    }, window, buffer)
    eq("first_name.lua", render())

    vim.api.nvim_buf_set_name(bufnr, "second_name.lua")
    eq("second_name.lua", render())
  end)

  it("resumes coroutine items until dead", function()
    local render = processor.new({
      "<",
      function()
        return coroutine.create(function()
          coroutine.yield("intermediate")
          return "done"
        end)
      end,
      ">",
    }, window, buffer)
    eq("<done>", render())
  end)

  it("applies effects and skips nil effect results", function()
    local render = processor.new({
      "[",
      function()
        return "abcdef", function(s)
          return string.sub(s, 1, 3)
        end
      end,
      "|",
      function()
        return "drop", function()
          return nil
        end
      end,
      "]",
    }, window, buffer)
    eq("[abc|]", render())
  end)
end)
