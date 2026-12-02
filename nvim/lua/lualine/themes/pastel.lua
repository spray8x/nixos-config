-- lualine theme: use with  require("lualine").setup({ options = { theme = "pastel" } })
local c = require("pastel").palette

local function mode(fill)
  return {
    a = { fg = c.onFill, bg = fill, gui = "bold" },
    b = { fg = c.text, bg = c.surface },
    c = { fg = c.subtext, bg = c.mantle },
  }
end

return {
  normal = mode(c.pinkF),
  insert = mode(c.mintF),
  visual = mode(c.lavenderF),
  replace = mode(c.redF),
  command = mode(c.yellowF),
  terminal = mode(c.blueF),
  inactive = {
    a = { fg = c.muted, bg = c.mantle },
    b = { fg = c.muted, bg = c.mantle },
    c = { fg = c.muted, bg = c.mantle },
  },
}
