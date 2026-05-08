-- Active mode highlight groups
local active_links = {
  ElCommand = "Constant",
  ElCommandCV = "Statusline",
  ElCommandEx = "Statusline",
  ElConfirm = "Statusline",
  ElInsertCompletion = "Statusline",
  ElInsert = "MsgSeparator",
  ElMore = "Statusline",
  ElNormal = "Function",
  ElNormalOperatorPending = "Statusline",
  ElPrompt = "Statusline",
  ElReplace = "Statusline",
  ElSBlock = "Statusline",
  ElSelect = "Statusline",
  ElShell = "Statusline",
  ElSLine = "Statusline",
  ElTerm = "Statusline",
  ElVirtualReplace = "Statusline",
  ElVisualBlock = "Statusline",
  ElVisualLine = "Statusline",
  ElVisual = "Statusline",
}

for name, target in pairs(active_links) do
  vim.api.nvim_set_hl(0, name, { default = true, link = target })
  vim.api.nvim_set_hl(0, name .. "Inactive", { default = true, link = name })
end
