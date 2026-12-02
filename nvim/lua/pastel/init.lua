-- pastel: dark plum colorscheme matching the Hyprland/kitty setup.
-- Bright pastel accents are used for text, pastel "F" fills for backgrounds
-- (with dark `onFill` text on top of them).

local M = {}

M.palette = {
  -- surfaces (deep plum, same as kitty / the TTY)
  base = "#1d1428",
  mantle = "#170f20",
  surface = "#2e2140",
  overlay = "#4a3863",
  -- text
  text = "#ecdff5",
  subtext = "#c9b4df",
  muted = "#9a85b3",
  onFill = "#1d1428", -- text drawn on top of a pastel fill
  -- text accents (bright pastels)
  pink = "#ff8fc6",
  magenta = "#e58ad8",
  purple = "#c3a6ee",
  blue = "#8fb4f0",
  green = "#8fdcc0",
  orange = "#ffb89a",
  yellow = "#f5d58a",
  red = "#f58aa8",
  cyan = "#9adfe6",
  -- pastel fills
  pinkF = "#ff7eb6",
  magentaF = "#d65bc0",
  purpleF = "#a779e0",
  lavenderF = "#c3a6ee",
  blueF = "#8fb4f0",
  mintF = "#8fdcc0",
  peachF = "#ffb89a",
  yellowF = "#f5d58a",
  redF = "#f58aa8",
  -- dark diff tints
  addBg = "#1f3a33",
  changeBg = "#262b4a",
  deleteBg = "#40202f",
  textBg = "#33406b",
}

M.opts = {
  -- let the translucent kitty background show through
  transparent = true,
}

function M.setup(opts)
  M.opts = vim.tbl_deep_extend("force", M.opts, opts or {})
end

function M.load()
  local c = M.palette
  local bg = M.opts.transparent and "NONE" or c.base

  vim.cmd("highlight clear")
  if vim.fn.exists("syntax_on") == 1 then
    vim.cmd("syntax reset")
  end
  vim.o.termguicolors = true
  vim.o.background = "dark"
  vim.g.colors_name = "pastel"

  local function link(to)
    return { link = to }
  end

  local groups = {
    -- editor ---------------------------------------------------------------
    Normal = { fg = c.text, bg = bg },
    NormalNC = { fg = c.text, bg = bg },
    NormalFloat = { fg = c.text, bg = c.mantle },
    FloatBorder = { fg = c.pinkF, bg = c.mantle },
    FloatTitle = { fg = c.pink, bg = c.mantle, bold = true },
    Cursor = { fg = c.base, bg = c.pink },
    lCursor = link("Cursor"),
    CursorIM = link("Cursor"),
    CursorLine = { bg = c.mantle },
    CursorColumn = { bg = c.mantle },
    ColorColumn = { bg = c.mantle },
    CursorLineNr = { fg = c.pink, bold = true },
    LineNr = { fg = c.muted },
    SignColumn = { fg = c.muted, bg = bg },
    FoldColumn = { fg = c.muted, bg = bg },
    Folded = { fg = c.subtext, bg = c.mantle },
    VertSplit = { fg = c.overlay },
    WinSeparator = { fg = c.overlay },
    Visual = { bg = c.surface },
    VisualNOS = { bg = c.surface },
    Search = { fg = c.onFill, bg = c.yellowF },
    CurSearch = { fg = c.onFill, bg = c.pinkF, bold = true },
    IncSearch = { fg = c.onFill, bg = c.pinkF },
    Substitute = { fg = c.onFill, bg = c.redF },
    MatchParen = { fg = c.pink, bg = c.surface, bold = true },
    NonText = { fg = c.overlay },
    Whitespace = { fg = c.overlay },
    EndOfBuffer = { fg = c.base },
    SpecialKey = { fg = c.overlay },
    Conceal = { fg = c.muted },
    Directory = { fg = c.blue },
    Title = { fg = c.pink, bold = true },
    ErrorMsg = { fg = c.red, bold = true },
    WarningMsg = { fg = c.orange },
    ModeMsg = { fg = c.text, bold = true },
    MoreMsg = { fg = c.green },
    Question = { fg = c.purple },
    WildMenu = { bg = c.surface },
    StatusLine = { fg = c.text, bg = c.mantle },
    StatusLineNC = { fg = c.muted, bg = c.mantle },
    TabLine = { fg = c.muted, bg = c.mantle },
    TabLineFill = { bg = c.mantle },
    TabLineSel = { fg = c.onFill, bg = c.pinkF, bold = true },
    WinBar = { fg = c.subtext, bg = bg },
    WinBarNC = { fg = c.muted, bg = bg },
    Pmenu = { fg = c.text, bg = c.mantle },
    PmenuSel = { fg = c.text, bg = c.surface, bold = true },
    PmenuSbar = { bg = c.surface },
    PmenuThumb = { bg = c.overlay },
    QuickFixLine = { bg = c.surface, bold = true },
    SpellBad = { undercurl = true, sp = c.red },
    SpellCap = { undercurl = true, sp = c.yellow },
    SpellLocal = { undercurl = true, sp = c.blue },
    SpellRare = { undercurl = true, sp = c.purple },

    -- classic syntax -------------------------------------------------------
    Comment = { fg = c.muted, italic = true },
    Constant = { fg = c.orange },
    String = { fg = c.green },
    Character = { fg = c.green },
    Number = { fg = c.orange },
    Boolean = { fg = c.orange },
    Float = { fg = c.orange },
    Identifier = { fg = c.text },
    Function = { fg = c.purple },
    Statement = { fg = c.magenta },
    Conditional = { fg = c.magenta },
    Repeat = { fg = c.magenta },
    Label = { fg = c.magenta },
    Operator = { fg = c.pink },
    Keyword = { fg = c.magenta },
    Exception = { fg = c.magenta },
    PreProc = { fg = c.pink },
    Include = { fg = c.pink },
    Define = { fg = c.pink },
    Macro = { fg = c.pink },
    PreCondit = { fg = c.pink },
    Type = { fg = c.blue },
    StorageClass = { fg = c.blue },
    Structure = { fg = c.blue },
    Typedef = { fg = c.blue },
    Special = { fg = c.cyan },
    SpecialChar = { fg = c.cyan },
    Tag = { fg = c.magenta },
    Delimiter = { fg = c.subtext },
    SpecialComment = { fg = c.muted, italic = true },
    Debug = { fg = c.red },
    Underlined = { fg = c.blue, underline = true },
    Ignore = { fg = c.muted },
    Error = { fg = c.red },
    Todo = { fg = c.onFill, bg = c.yellowF, bold = true },
    Added = { fg = c.green },
    Changed = { fg = c.blue },
    Removed = { fg = c.red },

    -- treesitter -----------------------------------------------------------
    ["@variable"] = { fg = c.text },
    ["@variable.builtin"] = { fg = c.magenta, italic = true },
    ["@variable.parameter"] = { fg = c.orange },
    ["@variable.member"] = { fg = c.cyan },
    ["@property"] = { fg = c.cyan },
    ["@constant"] = link("Constant"),
    ["@constant.builtin"] = { fg = c.orange, bold = true },
    ["@module"] = { fg = c.yellow },
    ["@string"] = link("String"),
    ["@string.escape"] = { fg = c.pink },
    ["@string.regexp"] = { fg = c.cyan },
    ["@character"] = link("Character"),
    ["@number"] = link("Number"),
    ["@boolean"] = link("Boolean"),
    ["@function"] = link("Function"),
    ["@function.builtin"] = { fg = c.purple, italic = true },
    ["@function.call"] = link("Function"),
    ["@function.method"] = link("Function"),
    ["@constructor"] = { fg = c.blue },
    ["@keyword"] = link("Keyword"),
    ["@keyword.return"] = { fg = c.pink },
    ["@keyword.operator"] = { fg = c.pink },
    ["@operator"] = link("Operator"),
    ["@type"] = link("Type"),
    ["@type.builtin"] = { fg = c.blue, italic = true },
    ["@attribute"] = { fg = c.yellow },
    ["@comment"] = link("Comment"),
    ["@punctuation.delimiter"] = { fg = c.subtext },
    ["@punctuation.bracket"] = { fg = c.subtext },
    ["@tag"] = { fg = c.magenta },
    ["@tag.attribute"] = { fg = c.yellow },
    ["@tag.delimiter"] = { fg = c.subtext },
    ["@markup.heading"] = { fg = c.pink, bold = true },
    ["@markup.strong"] = { bold = true },
    ["@markup.italic"] = { italic = true },
    ["@markup.link"] = { fg = c.blue, underline = true },
    ["@markup.raw"] = { fg = c.green },
    ["@diff.plus"] = { fg = c.green },
    ["@diff.minus"] = { fg = c.red },
    ["@diff.delta"] = { fg = c.blue },

    -- lsp ------------------------------------------------------------------
    LspReferenceText = { bg = c.surface },
    LspReferenceRead = { bg = c.surface },
    LspReferenceWrite = { bg = c.surface, bold = true },
    LspInlayHint = { fg = c.muted, bg = c.mantle },
    LspSignatureActiveParameter = { underline = true, bold = true },

    -- diagnostics ----------------------------------------------------------
    DiagnosticError = { fg = c.red },
    DiagnosticWarn = { fg = c.yellow },
    DiagnosticInfo = { fg = c.blue },
    DiagnosticHint = { fg = c.cyan },
    DiagnosticOk = { fg = c.green },
    DiagnosticVirtualTextError = { fg = c.red },
    DiagnosticVirtualTextWarn = { fg = c.yellow },
    DiagnosticVirtualTextInfo = { fg = c.blue },
    DiagnosticVirtualTextHint = { fg = c.cyan },
    DiagnosticUnderlineError = { undercurl = true, sp = c.red },
    DiagnosticUnderlineWarn = { undercurl = true, sp = c.yellow },
    DiagnosticUnderlineInfo = { undercurl = true, sp = c.blue },
    DiagnosticUnderlineHint = { undercurl = true, sp = c.cyan },

    -- git / diff -----------------------------------------------------------
    DiffAdd = { bg = c.addBg },
    DiffChange = { bg = c.changeBg },
    DiffDelete = { fg = c.red, bg = c.deleteBg },
    DiffText = { bg = c.textBg, bold = true },
    GitSignsAdd = { fg = c.green },
    GitSignsChange = { fg = c.blue },
    GitSignsDelete = { fg = c.red },

    -- telescope ------------------------------------------------------------
    TelescopeNormal = { fg = c.text, bg = c.mantle },
    TelescopeBorder = { fg = c.pinkF, bg = c.mantle },
    TelescopePromptNormal = { fg = c.text, bg = c.surface },
    TelescopePromptBorder = { fg = c.surface, bg = c.surface },
    TelescopePromptTitle = { fg = c.onFill, bg = c.pinkF, bold = true },
    TelescopePromptPrefix = { fg = c.pink },
    TelescopePreviewTitle = { fg = c.onFill, bg = c.mintF, bold = true },
    TelescopeResultsTitle = { fg = c.mantle, bg = c.mantle },
    TelescopeSelection = { fg = c.text, bg = c.surface, bold = true },
    TelescopeMatching = { fg = c.pink, bold = true },

    -- mini.nvim / misc plugins --------------------------------------------
    MiniIndentscopeSymbol = { fg = c.pinkF },
    MiniCursorword = { underline = true },
    MiniTrailspace = { bg = c.deleteBg },
    IblIndent = { fg = c.surface },
    IblScope = { fg = c.pinkF },
    WhichKey = { fg = c.pink },
    WhichKeyGroup = { fg = c.purple },
    WhichKeyDesc = { fg = c.text },
    WhichKeySeparator = { fg = c.muted },
    WhichKeyFloat = link("NormalFloat"),
  }

  for name, spec in pairs(groups) do
    vim.api.nvim_set_hl(0, name, spec)
  end

  -- :terminal colours match kitty
  local term = {
    c.overlay, c.red, c.green, c.yellow, c.blue, c.purple, c.cyan, c.subtext,
    "#6b5788", "#ff9cc4", "#a6e8d0", "#ffe3a0", "#a9c7f7", c.pinkF, "#b0e8ee", "#f7e6fb",
  }
  for i, color in ipairs(term) do
    vim.g["terminal_color_" .. (i - 1)] = color
  end
end

return M
