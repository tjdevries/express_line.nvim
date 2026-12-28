local sections = require("el.sections")
local eq = assert.are.same

describe("el.sections.highlight", function()
  local window = { win_id = 1000, is_active = true }
  local buffer = { bufnr = 1, name = "init.lua", is_active = true }

  it("highlights a single string item", function()
    local item = sections.highlight("ElNormal", "hello")
    eq("%#ElNormal#hello%*", item(window, buffer))
  end)

  it("highlights a single function item with (window, buffer)", function()
    local item = sections.highlight("ElNormal", function(win, buf)
      return string.format("%d:%s", win.win_id, buf.name)
    end)
    eq("%#ElNormal#1000:init.lua%*", item(window, buffer))
  end)

  it("highlights a table of string and function items with (window, buffer, higroup)", function()
    local item = sections.highlight("ElNormal", {
      "prefix:",
      function(win, buf)
        return string.format("%d:%s", win.win_id, buf.name)
      end,
    })
    eq("%#ElNormal#prefix:%*%#ElNormal#1000:init.lua%*", item(window, buffer))
  end)

  it("highlights active and inactive groups when higroup is a table", function()
    local item = sections.highlight({ active = "ElNormal", inactive = "ElNormalInactive" }, "mode")
    eq("%#ElNormal#mode%*", item(window, buffer))
    eq("%#ElNormalInactive#mode%*", item({ win_id = 1001, is_active = false }, buffer))
  end)
end)
