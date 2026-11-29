-- Trin 1: grundindstillinger, ingen plugins endnu.
-- Hver blok har en kommentar, så du ved hvad linjen gør.

-- Leader-tasten er mellemrum. Den skal sættes før plugins senere.
vim.g.mapleader = " "
vim.g.maplocalleader = " "

local opt = vim.opt

-- Linjenumre. Relative tal gør det let at hoppe med fx 5j eller 3k.
opt.number = true
opt.relativenumber = true

-- Indrykning: fire mellemrum, aldrig tab-tegn.
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.smartindent = true

-- Søgning: ignorér store/små bogstaver, medmindre du selv skriver et stort.
opt.ignorecase = true
opt.smartcase = true

-- Fjern highlight-rester fra sidste søgning med det samme efter du skrev den.
opt.incsearch = true

-- Farver: brug terminalens eget tema, ikke nvims egne 24-bit farver.
-- Med termguicolors slået fra maler nvim med terminalens 16 ANSI-farver,
-- så Ghosttys tema styrer farverne.
opt.termguicolors = false

-- Hold altid en kolonne fri til LSP-tegn, så teksten ikke hopper.
opt.signcolumn = "yes"

-- Behold mindst otte linjer over og under markøren.
opt.scrolloff = 8

-- Nye vinduer åbner til højre og nedad.
opt.splitright = true
opt.splitbelow = true

-- Del system-klippebordet, så yy og p virker sammen med macOS.
opt.clipboard = "unnamedplus"

-- Gem fortryd-historik på disk, så undo virker efter du lukker filen.
opt.undofile = true

-- Musen virker i alle tilstande.
opt.mouse = "a"

-- Hurtigere svar på tastatur-sekvenser (fx leader-bindinger).
opt.timeoutlen = 400

-- Et par bindinger. Flere kommer med de næste trin.
local map = vim.keymap.set

-- Leder + h slukker søge-highlight.
map("n", "<leader>h", "<cmd>nohlsearch<cr>", { desc = "Sluk søge-highlight" })

-- Leder + w gemmer filen.
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Gem fil" })

-- Transparens: ryd baggrunden, så Ghosttys baggrund skinner igennem.
-- Kører hver gang et farvetema loades, og én gang nu ved opstart.
local function clear_background()
  for _, group in ipairs({
    "Normal", "NormalNC", "NormalFloat", "FloatBorder",
    "SignColumn", "LineNr", "EndOfBuffer",
    "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeEndOfBuffer",
  }) do
    vim.cmd("highlight " .. group .. " ctermbg=NONE guibg=NONE")
  end
end

vim.api.nvim_create_autocmd("ColorScheme", {
  callback = clear_background,
})
clear_background()

-- Plugins via vim.pack, nvims indbyggede plugin-manager (0.12+).
-- Ingen ekstern manager. vim.pack kloner og loader selv.

-- Byg-hook: kør :TSUpdate når treesitter opdateres.
-- Erstatter lazy's build-felt. Skal stå FØR vim.pack.add,
-- ellers fanger den ikke install-hændelsen.
vim.api.nvim_create_autocmd("PackChanged", {
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if name == "nvim-treesitter" and kind == "update" then
      -- Kommandoen bor i pluginen, så load den hvis den ikke er aktiv.
      if not ev.data.active then
        vim.cmd.packadd("nvim-treesitter")
      end
      vim.cmd("TSUpdate")
    elseif name == "telescope-fzf-native.nvim" and (kind == "install" or kind == "update") then
      -- Kompiler fzf-native. :wait() så den er færdig før load_extension.
      vim.system({ "make" }, { cwd = ev.data.path }):wait()
    end
  end,
})

-- Hent og load plugins. Første gang kloner vim.pack fra GitHub.
-- confirm = false: spørg ikke før install, da init.lua styrer listen.
vim.pack.add({
  {
    src = "https://github.com/nvim-treesitter/nvim-treesitter",
    -- main-grenen er den aktive. master er frosset og virker ikke på 0.12.
    version = "main",
  },
  -- plenary er afhængighed for telescope og neo-tree. Skal med, da
  -- vim.pack ikke selv henter afhængigheder. Står før dem der bruger den.
  { src = "https://github.com/nvim-lua/plenary.nvim" },
  { src = "https://github.com/nvim-telescope/telescope.nvim" },
  -- neo-tree og dens to øvrige afhængigheder.
  { src = "https://github.com/MunifTanjim/nui.nvim" },
  { src = "https://github.com/nvim-tree/nvim-web-devicons" },
  { src = "https://github.com/nvim-neo-tree/neo-tree.nvim" },
  -- fzf-native: kompileret hurtig-sorterer til telescope. Bygges med make.
  { src = "https://github.com/nvim-telescope/telescope-fzf-native.nvim" },
  -- gitsigns: git-tegn i venstre kant (tilføjet, ændret, slettet).
  { src = "https://github.com/lewis6991/gitsigns.nvim" },
  -- which-key: viser en popup med mulige taster efter leder.
  { src = "https://github.com/folke/which-key.nvim" },
  -- flash: hop til et sted på skærmen med labels.
  { src = "https://github.com/folke/flash.nvim" },
}, { confirm = false })

-- Treesitter: forstår kodens struktur og farver den præcist.
-- main-grenen installerer parsere med install{} og lader nvims kerne
-- stå for selve farvningen via vim.treesitter.start().

-- Installer parserne. Kører asynkront, og springer dem over der findes.
require("nvim-treesitter").install({
  "c", "python", "lua", "vim", "vimdoc",
  "bash", "markdown", "markdown_inline",
})

-- Tænd highlight og indrykning pr. filtype.
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "c", "cpp", "python", "lua", "vim", "sh", "bash", "markdown" },
  callback = function()
    -- Neovims kerne leverer farvningen; start kobler den på bufferen.
    pcall(vim.treesitter.start)
    -- Treesitter-indrykning (eksperimentel på main-grenen).
    vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end,
})

-- Trin 5: LSP med nvims indbyggede vim.lsp (0.11+). Ingen nvim-lspconfig.
-- Hver server defineres med vim.lsp.config og tændes med vim.lsp.enable.

-- C og C++: clangd. Formatterer også selv over LSP.
vim.lsp.config("clangd", {
  cmd = { "clangd", "--background-index" },
  filetypes = { "c", "cpp", "objc", "objcpp" },
  -- root_markers finder projektroden. Mangler de, kører clangd på den ene fil.
  root_markers = { "compile_commands.json", "compile_flags.txt", ".clangd", ".git" },
})

-- Python-typer, completion og go-to-definition: basedpyright.
vim.lsp.config("basedpyright", {
  cmd = { "basedpyright-langserver", "--stdio" },
  filetypes = { "python" },
  root_markers = {
    "pyproject.toml", "setup.py", "setup.cfg",
    "requirements.txt", "pyrightconfig.json", ".git",
  },
})

-- Python lint og formattering: ruff. Kører sammen med basedpyright.
vim.lsp.config("ruff", {
  cmd = { "ruff", "server" },
  filetypes = { "python" },
  root_markers = { "pyproject.toml", "ruff.toml", ".ruff.toml", ".git" },
})

-- Tænd de tre servere.
vim.lsp.enable({ "clangd", "basedpyright", "ruff" })

-- Vis diagnostik-tekst inde i linjen, og sortér efter alvor.
vim.diagnostic.config({
  virtual_text = true,
  severity_sort = true,
})

-- Taster der kun gælder når en LSP-server er koblet på bufferen.
-- nvim 0.11 har allerede: K (hover), grn (omdøb), gra (handling),
-- grr (referencer), gri (implementering), [d og ]d (diagnostik).
-- Her tilføjer vi go-to-definition.
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    local function nmap(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, desc = desc })
    end
    nmap("gd", vim.lsp.buf.definition, "Gå til definition")
    nmap("gD", vim.lsp.buf.declaration, "Gå til deklaration")
    nmap("<leader>f", function() vim.lsp.buf.format() end, "Formatér filen")
  end,
})

-- Formatér ved gem. Python går til ruff, C og andet til clangd.
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function(args)
    if vim.bo[args.buf].filetype == "python" then
      vim.lsp.buf.format({ bufnr = args.buf, name = "ruff" })
    else
      vim.lsp.buf.format({ bufnr = args.buf })
    end
  end,
})

-- Trin 7: Telescope, fuzzy søgning efter filer, tekst og mere.
require("telescope").setup({
  pickers = {
    -- Brug fd til fil-søgning. Tag skjulte filer med, men ikke .git.
    find_files = {
      find_command = { "fd", "--type", "f", "--hidden", "--exclude", ".git" },
    },
  },
})

-- Tænd fzf-native som sorterer. pcall: fejl ikke hvis make ikke er kørt endnu.
pcall(require("telescope").load_extension, "fzf")

-- Taster under leder + f (find).
local tb = require("telescope.builtin")
map("n", "<leader>ff", tb.find_files, { desc = "Find filer" })
map("n", "<leader>fg", tb.live_grep, { desc = "Søg i tekst (ripgrep)" })
map("n", "<leader>fb", tb.buffers, { desc = "Åbne buffere" })
map("n", "<leader>fh", tb.help_tags, { desc = "Søg i hjælp" })
map("n", "<leader>fo", tb.oldfiles, { desc = "Seneste filer" })

-- Trin 8: neo-tree, file-tree i en sidebar.
require("neo-tree").setup({
  -- Luk nvim hvis neo-tree er det sidste åbne vindue.
  close_if_last_window = true,
  filesystem = {
    -- Følg den fil du er i, og marker den i træet.
    follow_current_file = { enabled = true },
    -- Opdater træet når filer ændres på disken.
    use_libuv_file_watcher = true,
    -- Vis skjulte filer og gitignorerede filer (dæmpet).
    filtered_items = { hide_dotfiles = false, hide_gitignored = false },
  },
})

-- Leder + e åbner og lukker sidebaren.
map("n", "<leader>e", "<cmd>Neotree toggle<cr>", { desc = "File-tree" })

-- Trin 9: gitsigns, git-tegn i kanten.
require("gitsigns").setup()

-- Trin 10: which-key, popup der viser mulige taster efter leder.
require("which-key").setup()

-- Trin 11: flash, hop til et sted med labels.
require("flash").setup()
-- Enter i normal mode starter et flash-hop.
map("n", "<cr>", function() require("flash").jump() end, { desc = "Flash-hop" })
