-- Trin 1: grundindstillinger, ingen plugins endnu.
-- Hver blok har en kommentar, så du ved hvad linjen gør.

-- Leader-tasten er mellemrum. Den skal sættes før plugins senere.
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- vim-visual-multi: slå opstart-advarslen fra. Den skyldes at which-key
-- ejer [ og ], så VM ikke kan bruge dem til Goto Prev/Next. Harmløst.
vim.g.VM_show_warnings = 0

local opt = vim.opt

-- Linjenumre. Relative tal gør det let at hoppe med fx 5j eller 3k.
opt.number = true
opt.relativenumber = true

-- Indrykning: fire mellemrum, aldrig tab-tegn.
opt.expandtab = true
opt.shiftwidth = 4
opt.tabstop = 4
opt.smartindent = true

-- C, C++ og Swift bruger to mellemrum, så din egen indrykning følger formatteren.
-- clangd formaterer C og C++ ved gem (LLVM-standard er to mellemrum), og
-- swift-format bruger også to. Uden det her ville du skrive fire og se dem
-- rettet til to ved hvert gem.
vim.api.nvim_create_autocmd("FileType", {
    pattern = { "c", "cpp", "objc", "objcpp", "swift" },
    callback = function()
        vim.bo.shiftwidth = 2
        vim.bo.tabstop = 2
        vim.bo.softtabstop = 2
    end,
})

-- Søgning: ignorér store/små bogstaver, medmindre du selv skriver et stort.
opt.ignorecase = true
opt.smartcase = true

-- Fjern highlight-rester fra sidste søgning med det samme efter du skrev den.
opt.incsearch = true

-- Farver: 24-bit, så temaet maler med fuld palet.
-- Slået til, fordi completion-menuen og andre popups er flade og grimme med
-- terminalens 16 ANSI-farver. Temaet er base24-github-dark, der matcher Rex'
-- merino-dark, så farverne ligner Rex selvom nvim nu maler dem selv.
-- Transparensen nedenfor lader Rex' baggrund skinne igennem i kode-området.
opt.termguicolors = true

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

-- jk i insert mode går til normal mode.
map("i", "jk", "<esc>", { desc = "Til normal mode" })

-- Ctrl-h/j/k/l hopper mellem splits. Virker også ind og ud af neo-tree,
-- da neo-tree bare er et vindue.
map("n", "<C-h>", "<C-w>h", { desc = "Vindue venstre" })
map("n", "<C-j>", "<C-w>j", { desc = "Vindue ned" })
map("n", "<C-k>", "<C-w>k", { desc = "Vindue op" })
map("n", "<C-l>", "<C-w>l", { desc = "Vindue højre" })

-- Transparens: ryd baggrunden, så terminalens baggrund skinner igennem.
-- Floats (NormalFloat, FloatBorder) holdes UDE af listen med vilje, så
-- completion-menuen og andre popups beholder temaets faste baggrund.
-- Kører hver gang et farvetema loades, og én gang nu ved opstart.
local function clear_background()
    for _, group in ipairs({
        "Normal", "NormalNC",
        "SignColumn", "LineNr", "EndOfBuffer",
        "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeEndOfBuffer",
        "TabLine", "TabLineFill", "TabLineSel",
        -- Snippet-pladsholdere (clangd folder en funktion ud med en tabstop pr.
        -- parameter): ryd baggrunden, så de ikke vises som mørke kasser.
        "SnippetTabstop", "SnippetTabstopActive",
        -- Den aktive parameter i signatur-hjælpen har også en mørk grå kasse
        -- (#2f3742). Ryd den, så parameteren ikke står i en sort boks. Gælder
        -- både blinks og den native LSP-signatur (noice bruger samme gruppe).
        "BlinkCmpSignatureHelpActiveParameter", "LspSignatureActiveParameter",
    }) do
        vim.cmd("highlight " .. group .. " ctermbg=NONE guibg=NONE")
    end
end

vim.api.nvim_create_autocmd("ColorScheme", {
    callback = clear_background,
})
clear_background()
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
            -- pcall: midt i en update kan modul-state være halvt skiftet, og
            -- en fejl her må ikke stoppe resten af opstarten.
            pcall(function()
                if not ev.data.active then
                    vim.cmd.packadd("nvim-treesitter")
                end
                vim.cmd("TSUpdate")
            end)
        elseif name == "telescope-fzf-native.nvim" and (kind == "install" or kind == "update") then
            -- Kompiler fzf-native. :wait() så den er færdig før load_extension.
            vim.system({ "make" }, { cwd = ev.data.path }):wait()
        end
    end,
})

-- Hent og load plugins. Første gang kloner vim.pack fra GitHub.
-- confirm = false: spørg ikke før install, da init.lua styrer listen.
vim.pack.add({
    -- tinted-nvim: base16/base24-temaer (færdige schemes, ingen custom). Vi
    -- bruger base24-github-dark, der matcher Rex' tema "merino-dark" farve for
    -- farve (begge er GitHub Dark: baggrund #0d1117, blå #58a6ff, grøn #3fb950).
    { src = "https://github.com/tinted-theming/tinted-nvim" },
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
    -- lazydev: typer for nvim og dine plugins når du redigerer din config.
    { src = "https://github.com/folke/lazydev.nvim" },
    -- mini.nvim: samling af små moduler. Vi bruger mini.tabline til buffer-faner.
    { src = "https://github.com/nvim-mini/mini.nvim" },
    -- lualine: statuslinje.
    { src = "https://github.com/nvim-lualine/lualine.nvim" },
    -- noice: pænere kommandolinje og beskeder. nvim-notify er dens notifikationer.
    -- nui.nvim står allerede i listen ovenfor.
    { src = "https://github.com/rcarriga/nvim-notify" },
    { src = "https://github.com/folke/noice.nvim" },
    -- trouble: panel med diagnostik på tværs af filer.
    { src = "https://github.com/folke/trouble.nvim" },
    -- todo-comments: fremhæv og søg TODO, FIXME osv.
    { src = "https://github.com/folke/todo-comments.nvim" },
    -- snacks: samling. Vi bruger dashboard og scroll (smooth scroll).
    { src = "https://github.com/folke/snacks.nvim" },
    -- zen-mode: distraktionsfri, centreret visning.
    { src = "https://github.com/folke/zen-mode.nvim" },
    -- vim-visual-multi: multi-cursor i Sublime-stil (Ctrl-N markerer næste).
    { src = "https://github.com/mg979/vim-visual-multi" },
    -- blink.cmp: completion-menu og snippets. Fuzzy-matcheren er skrevet i
    -- Rust og hentes som færdigt binært fra release-tagget, så vi pinner til
    -- 1.x. Uden en tag ville blink kræve cargo for at bygge selv.
    { src = "https://github.com/Saghen/blink.cmp", version = vim.version.range("^1") },
    -- friendly-snippets: VSCode-stil snippet-bibliotek (skriv "for", få en
    -- løkke). blink finder og loader dem selv, når pluginet er på rtp.
    { src = "https://github.com/rafamadriz/friendly-snippets" },
    -- smear-cursor: animeret markør med en smear-hale, når den flytter sig.
    { src = "https://github.com/sphamba/smear-cursor.nvim" },
}, { confirm = false })

-- Farvetema: base24-github-dark via tinted-nvim. Matcher Rex' tema merino-dark
-- farve for farve. transparent lader terminalens baggrund skinne igennem i
-- kode-området; floats (NormalFloat/FloatBorder) holdes ude af clear_background,
-- så completion-menuen beholder temaets faste baggrund. colorscheme-kommandoen
-- udløser ColorScheme, så clear_background kører bagefter.
require("tinted-nvim").setup({
    default_scheme = "base24-github-dark",
    ui = { transparent = true },
})
vim.cmd.colorscheme("base24-github-dark")

-- Ikoner: mini.icons. Sat tidligt, og mock gør at de andre plugins
-- (neo-tree, telescope, lualine) bruger mini.icons i stedet for devicons.
require("mini.icons").setup()
MiniIcons.mock_nvim_web_devicons()

-- Treesitter: forstår kodens struktur og farver den præcist.
-- main-grenen installerer parsere med install{} og lader nvims kerne
-- stå for selve farvningen via vim.treesitter.start().

-- main-grenen kompilerer hver parser med tree-sitter CLI'en. Mangler den,
-- fejler install med ENOENT (cmd): 'tree-sitter'. Advar tydeligt i stedet,
-- så det ikke ligner en config-fejl. Installér den med:
--   brew install tree-sitter-cli
-- (formlen `tree-sitter` giver kun biblioteket, ikke kommandoen).
if vim.fn.executable("tree-sitter") == 0 then
    vim.schedule(function()
        vim.notify(
            "tree-sitter CLI mangler: parsere kan ikke kompileres. "
                .. "Kør `brew install tree-sitter-cli`.",
            vim.log.levels.WARN
        )
    end)
end

-- Parserne vi vil have. install() kører asynkront og springer dem over, der findes.
local ts_parsers = {
    "c", "python", "lua", "vim", "vimdoc",
    "bash", "markdown", "markdown_inline",
    "swift",
}

-- Kold start: vim.pack.add tjekker ikke altid version=main ud ved første klon,
-- så treesitter lander på den frosne master, hvor .install ikke findes, og
-- init fejler på `attempt to call field 'install' (a nil value)`.
-- Fang det: mangler .install, så flyt til main med en update, og prøv igen i
-- samme opstart. Rens HELE nvim-treesitter.* fra require-cachen hver gang,
-- da .install delegerer til undermodulet nvim-treesitter.install, som ellers
-- bliver hængende i master-udgaven og fejler når det kaldes.
local function fresh_require_ts()
    for k in pairs(package.loaded) do
        if k == "nvim-treesitter" or k:match("^nvim%-treesitter%.") then
            package.loaded[k] = nil
        end
    end
    local ok, ts = pcall(require, "nvim-treesitter")
    return ok and ts or nil
end

local function install_parsers()
    local ts = fresh_require_ts()
    if not ts or type(ts.install) ~= "function" then
        return false
    end
    -- pcall: selve install-kaldet må heller ikke kaste en traceback.
    return pcall(ts.install, ts_parsers)
end

if not install_parsers() then
    -- Frisk klon på master: flyt til main, og prøv igen med renset cache.
    pcall(vim.pack.update, { "nvim-treesitter" }, { force = true })
    if not install_parsers() then
        vim.schedule(function()
            vim.notify(
                "nvim-treesitter: main-grenen kunne ikke loades. "
                    .. "Kør `:lua vim.pack.update()` og genstart.",
                vim.log.levels.WARN
            )
        end)
    end
end

-- Tænd highlight og indrykning pr. filtype.
vim.api.nvim_create_autocmd("FileType", {
    pattern = { "c", "cpp", "python", "lua", "vim", "sh", "bash", "markdown", "swift" },
    callback = function()
        -- Neovims kerne leverer farvningen; start kobler den på bufferen.
        pcall(vim.treesitter.start)
        -- Treesitter-indrykning (eksperimentel på main-grenen).
        vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end,
})

-- Trin 4.5: blink.cmp, completion-menu og snippets.
-- Skal stå før LSP-sektionen, så get_lsp_capabilities() findes, når serverne
-- defineres. blink henter sin færdige Rust-matcher første gang nvim starter;
-- indtil den er hentet, advarer den og falder tilbage på en Lua-matcher.
require("blink.cmp").setup({
    -- 'enter': <Tab>/<S-Tab> hopper frem og tilbage i et snippet. <C-n>/<C-p>
    -- vælger, <C-space> åbner menuen.
    -- Presettets eget <CR> er 'accept', som kun tager et forslag, hvis et punkt
    -- allerede er valgt, og ellers falder tilbage på en ny linje (mini.pairs).
    -- 'select_and_accept' vælger i stedet punkt 1 selv, når intet er valgt, og
    -- tager det, så Enter altid tager det øverste forslag, mens menuen er åben.
    -- <C-y> binder presettet slet ikke, så den tilføjes her med samme handling.
    -- Vil du have en ny linje med menuen åben, så luk den først med <C-e>.
    keymap = {
        preset = "enter",
        ["<CR>"] = { "select_and_accept", "fallback" },
        ["<C-y>"] = { "select_and_accept", "fallback" },
    },
    -- Et LSP-forslag kan selv være et snippet (fx en funktion der folder
    -- parentesen og pladsholdere ud). Dem folder blink ud via nvims native
    -- vim.snippet. friendly-snippets som egen kilde er fjernet ovenfor.
    snippets = { preset = "default" },
    sources = {
        -- Kun LSP (funktioner, variabler og deres dokumentation), stier og ord
        -- fra bufferen. "snippets" (friendly-snippets) er taget ud, så menuen
        -- ikke fyldes med snippet-forslag; kun rigtige LSP-forslag er tilbage.
        default = { "lsp", "path", "buffer" },
    },
    completion = {
        menu = {
            -- Ramme om menuen, så den læser som en kasse og ikke en blok.
            border = "rounded",
            draw = {
                -- Kolonner: type-ikon, navnet, og typens navn yderst til højre.
                columns = {
                    { "kind_icon" },
                    { "label", "label_description", gap = 1 },
                    { "kind" },
                },
            },
        },
        documentation = {
            -- Vis dokumentationen for det valgte forslag efter en kort pause.
            auto_show = true,
            auto_show_delay_ms = 200,
            window = { border = "rounded" },
        },
    },
    -- Signatur-hjælp mens du skriver argumenter (eksperimentel i blink).
    signature = { enabled = true, window = { border = "rounded" } },
    -- Command-line: vis completion for :-kommandoer med det samme, så menuen
    -- popper op efter første tegn i stedet for først ved Tab. Rammen matcher
    -- menuen i bufferen.
    cmdline = {
        completion = {
            menu = { auto_show = true },
        },
    },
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

-- Lua til din egen config. lazydev styrer typerne for nvim og plugins.
require("lazydev").setup()
vim.lsp.config("lua_ls", {
    cmd = { "lua-language-server" },
    filetypes = { "lua" },
    root_markers = { ".luarc.json", ".luarc.jsonc", ".git" },
    settings = {
        Lua = {
            -- nvim kører LuaJIT.
            runtime = { version = "LuaJIT" },
            -- Klag ikke over vim-globalen.
            diagnostics = { globals = { "vim" } },
        },
    },
})

-- Swift: sourcekit-lsp fra Xcode-toolchainen (ligger også i /usr/bin).
-- Den virker bedst i et SwiftPM-projekt eller med en buildServer.json. I et
-- rent .xcodeproj som Koyomu giver den completion og go-to-definition pr. fil;
-- fuld kryds-fil-indeksering kræver et build-server-lag som xcode-build-server,
-- der ikke er installeret endnu. Objective-C bliver hos clangd.
vim.lsp.config("sourcekit", {
    cmd = { "sourcekit-lsp" },
    filetypes = { "swift" },
    root_markers = { "Package.swift", "buildServer.json", ".git" },
})

-- Giv hver server blinks completion-capabilities, men slå snippetSupport fra.
-- Så sender serverne IKKE snippet-forslag, og clangd folder ikke en funktion
-- ud med pladsholdere (int *a, int n, int target); den indsætter bare
-- funktionsnavnet som ren tekst. Det fjerner de mørke kasser og understregninger
-- på parametrene. Signatur-hjælp og dokumentation er uafhængige og består.
-- '*' gælder alle servere og flettes ind i konfigurationen ovenfor.
local caps = require("blink.cmp").get_lsp_capabilities()
caps.textDocument.completion.completionItem.snippetSupport = false
vim.lsp.config("*", { capabilities = caps })

-- Tænd serverne.
vim.lsp.enable({ "clangd", "basedpyright", "ruff", "lua_ls", "sourcekit" })

-- Vis diagnostik-tekst inde i linjen, og sortér efter alvor.
vim.diagnostic.config({
    virtual_text = true,
    severity_sort = true,
})

-- Swift formatteres med swift-format fra Xcode-toolchainen, ikke over LSP.
-- Den køres via xcrun, for toolchainens bin-mappe ligger ikke på PATH.
-- Buffer sendes på stdin, og resultatet lægges kun tilbage ved exit 0,
-- så en formatteringsfejl aldrig overskriver koden med en tom buffer.
local function swift_format(buf)
    if vim.fn.executable("xcrun") == 0 then
        return
    end
    local src = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    local out = vim.fn.systemlist({ "xcrun", "swift-format", "format", "-" }, src)
    if vim.v.shell_error ~= 0 or #out == 0 then
        return
    end
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, out)
end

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
        nmap("<leader>f", function()
            if vim.bo[ev.buf].filetype == "swift" then
                swift_format(ev.buf)
            else
                vim.lsp.buf.format()
            end
        end, "Formatér filen")
    end,
})

-- Formatér ved gem. Swift går til swift-format, Python til ruff, C og andet til clangd.
vim.api.nvim_create_autocmd("BufWritePre", {
    callback = function(args)
        if vim.bo[args.buf].filetype == "swift" then
            swift_format(args.buf)
        elseif vim.bo[args.buf].filetype == "python" then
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

-- Trin 12: mini-moduler.
-- pairs: luk parenteser, anførselstegn osv. automatisk.
require("mini.pairs").setup()
-- surround: tilføj (sa), slet (sd) og skift (sr) omsluttende tegn.
require("mini.surround").setup()
-- ai: smartere tekst-objekter, fx daf (slet funktion), dia (slet argument).
require("mini.ai").setup()
-- indentscope: vis det aktuelle indrykningsniveau som en streg.
require("mini.indentscope").setup()
-- Slå indentscope-stregen fra i særlige buffere, hvor den ser forkert ud.
vim.api.nvim_create_autocmd("FileType", {
    pattern = {
        "neo-tree", "trouble", "Trouble",
        "help", "lazy", "mason", "notify", "noice", "qf",
    },
    callback = function(ev) vim.b[ev.buf].miniindentscope_disable = true end,
})
-- Dashboardet sætter sin filtype med noautocmd, så FileType fanger den ikke.
-- snacks fyrer i stedet User SnacksDashboardOpened, når dashboardet er åbent.
vim.api.nvim_create_autocmd("User", {
    pattern = "SnacksDashboardOpened",
    callback = function(ev) vim.b[ev.buf].miniindentscope_disable = true end,
})
-- tabline: buffer-faner øverst (i stedet for bufferline, virker uden 24-bit).
require("mini.tabline").setup()

-- Trin 13: lualine statuslinje. auto afleder farver fra temaet.
require("lualine").setup({
    options = { theme = "auto" },
})

-- Trin 14: noice, pænere kommandolinje og beskeder.
-- notify har ingen baggrund når Normal er ryddet (transparens), så vi
-- giver den en fast farve. Det fjerner advarslen om NotifyBackground.
require("notify").setup({ background_colour = "#000000" })
-- Slå noices egen signatur-hjælp fra. blink viser allerede signaturen i en
-- rammet boks, så uden det her kom den to gange (blink øverst, noice nederst).
-- Hover (K) lader vi noice stå for.
require("noice").setup({
    lsp = {
        signature = { enabled = false },
    },
})

-- Trin 15: trouble, diagnostik-panel.
require("trouble").setup()
map("n", "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Diagnostik (alle filer)" })
map("n", "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", { desc = "Diagnostik (denne fil)" })
map("n", "<leader>xt", "<cmd>Trouble todo toggle<cr>", { desc = "TODO'er i panelet" })

-- Trin 16: todo-comments, fremhæv og søg TODO, FIXME osv.
require("todo-comments").setup()
map("n", "]t", function() require("todo-comments").jump_next() end, { desc = "Næste TODO" })
map("n", "[t", function() require("todo-comments").jump_prev() end, { desc = "Forrige TODO" })
map("n", "<leader>st", "<cmd>TodoTelescope<cr>", { desc = "Søg TODO'er" })

-- Trin 17: snacks dashboard, intro-skærm med recent files og ~/dev-projekter.

-- Find git-repoer under ~/dev (op til to niveauer), nyeste ændring først.
local function dev_projects()
    local root = vim.fn.expand("~/dev")
    local found = {}
    local function is_git(dir)
        return vim.uv.fs_stat(dir .. "/.git") ~= nil
    end
    local function scan(dir, depth)
        local fd = vim.uv.fs_scandir(dir)
        if not fd then return end
        while true do
            local name, t = vim.uv.fs_scandir_next(fd)
            if not name then break end
            if t == "directory" and name:sub(1, 1) ~= "." then
                local path = dir .. "/" .. name
                if is_git(path) then
                    local st = vim.uv.fs_stat(path)
                    found[#found + 1] = { path = path, mtime = st and st.mtime.sec or 0 }
                elseif depth > 0 then
                    scan(path, depth - 1)
                end
            end
        end
    end
    scan(root, 1)
    table.sort(found, function(a, b) return a.mtime > b.mtime end)
    local dirs = {}
    for _, p in ipairs(found) do dirs[#dirs + 1] = p.path end
    return dirs
end

require("snacks").setup({
    -- Smooth scroll, bl.a. på Ctrl-U og Ctrl-D.
    scroll = { enabled = true },
    dashboard = {
        enabled = true,
        preset = {
            -- Knapper. Handlingerne bruger Telescope via snacks' picker-fallback.
            keys = {
                { icon = " ", key = "f", desc = "Find fil",      action = ":lua Snacks.dashboard.pick('files')" },
                { icon = " ", key = "g", desc = "Søg i tekst",   action = ":lua Snacks.dashboard.pick('live_grep')" },
                { icon = " ", key = "r", desc = "Seneste filer", action = ":lua Snacks.dashboard.pick('oldfiles')" },
                { icon = " ", key = "c", desc = "Config",        action = ":lua Snacks.dashboard.pick('files', { cwd = vim.fn.stdpath('config') })" },
                { icon = " ", key = "q", desc = "Afslut",        action = ":qa" },
            },
        },
        sections = {
            { section = "header" },
            { section = "keys",  gap = 1,                 padding = 1 },
            { icon = " ",        title = "Seneste filer", section = "recent_files", indent = 2,          padding = 1 },
            -- Projekter: skift mappe og åbn fil-søgning når du vælger et.
            { icon = " ",        title = "Projekter",     section = "projects",     dirs = dev_projects, pick = true, limit = 8, indent = 2, padding = 1 },
        },
    },
})

-- Trin 18: zen-mode, distraktionsfri centreret visning.
require("zen-mode").setup()
map("n", "<leader>z", "<cmd>ZenMode<cr>", { desc = "Zen mode" })

-- Trin 19: smear-cursor, animeret markør-hale.
-- Kræver termguicolors (slået til ovenfor), da halen blandes i 24-bit.
-- transparent_bg_fallback_color: halen blandes mod baggrunden, men Normal er
-- transparent, så smear kender ikke Rex' baggrund. Sat til Rex' merino-dark
-- baggrund #0d1117; ret den, hvis du skifter Rex-tema og halen efterlader en
-- tonet kasse over koden.
-- Den fine hale er slået til: legacy_computing_symbols_support bruger ottendedels-
-- og diagonal-blokke fra U+1FB00, og pluginet tegner også oktanter fra U+1CC00.
-- Det KRÆVER en font med de glyffer. Rex skal køre JuliaMono, der dækker alle
-- 327 tegn pluginet bruger (verificeret mod fontfilen; Menlo havde kun 33 og
-- gav tofu). Sætter du en anden font i Rex uden U+1FB00, så slå de to flag fra
-- igen. use_diagonal_blocks er true som standard og virker nu, hvor legacy er på.
require("smear_cursor").setup({
    transparent_bg_fallback_color = "#0d1117",
    legacy_computing_symbols_support = true,
    legacy_computing_symbols_support_vertical_bars = true,
})
