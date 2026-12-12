--------------
--- LSP config
--------------
-- See 'plugins.ide' for the Plug specs
-- See $DOTVIM/after/lsp/ for individual LSP config overrides

---@class config.lsp
local M = {}

--- A callback executed when LSP engine attaches to a buffer.
vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("config.lsp.attach", { clear = true }),
  callback = function(args)
    if args.data ~= nil then
      local client = assert(vim.lsp.get_client_by_id(args.data.client_id))
      M.on_attach(client, args.buf)
    end
  end,
})
---@type fun(client: vim.lsp.Client, bufnr: integer)
M.on_attach = function(client, bufnr)

  -- Activate LSP status on attach (see a configuration below).
  require('lsp-status').on_attach(client)

  -- Keybindings
  -- https://github.com/neovim/nvim-lspconfig#keybindings-and-completion
  local bufmap = function(mode, lhs, rhs, opts)
    return vim.keymap.set(mode, lhs, rhs, vim.tbl_deep_extend("force", { remap = false, buffer = true }, opts or {}))
  end
  local nbufmap = function(lhs, rhs, opts) return bufmap('n', lhs, rhs, opts) end
  local function vim_cmd(x) return '<Cmd>' .. x .. '<CR>' end
  local function buf_command(...) vim.api.nvim_buf_create_user_command(bufnr, ...) end

  -- keymap for <count>gt (tabn) or gt (lsp)
  local gt_action = function(lsp_cmd)
    return function()
      local count = vim.v.count
      if count > 0 then vim.cmd(('tabn %d'):format(count))
      else vim.cmd(lsp_cmd)
      end
    end
  end

  -- See `:help vim.lsp.*` for documentation on any of the below functions
  if pcall(require, 'fzf-lua') then
    nbufmap('gr', vim_cmd 'lua require("fzf-lua").lsp_references { jump1 = true, silent = true }', { nowait = true })
    nbufmap('gd', vim_cmd 'lua require("fzf-lua").lsp_definitions { jump1 = true, silent = true }')
    nbufmap('gi', vim_cmd 'lua require("fzf-lua").lsp_implementations { jump1 = true, silent = true }')
    nbufmap('gt', gt_action('lua require("fzf-lua").lsp_typedefs { jump1 = true, silent = true }'))
  else
    nbufmap('gd', vim_cmd 'lua vim.lsp.buf.definition()')
    nbufmap('gr', vim_cmd 'lua vim.lsp.buf.references()', { nowait = true })
    nbufmap('gi', vim_cmd 'lua vim.lsp.buf.implementation()')
    nbufmap('gt', gt_action('lua vim.lsp.buf.type_definition()'))
  end
  nbufmap('gD', vim_cmd 'lua vim.lsp.buf.declaration()')
  nbufmap('[d', vim_cmd 'lua vim.diagnostic.goto_prev()',
    { desc = 'goto previous diagnostic item' })
  nbufmap(']d', vim_cmd 'lua vim.diagnostic.goto_next()',
    { desc = 'goto next diagnostic item' })
  nbufmap('[e', vim_cmd 'lua vim.diagnostic.goto_prev({ severity = vim.diagnostic.severity.ERROR })',
    { desc = 'goto previous error' })
  nbufmap(']e', vim_cmd 'lua vim.diagnostic.goto_next({ severity = vim.diagnostic.severity.ERROR })',
    { desc = 'goto next error' })
  --nbufmap('<space>wa', vim_cmd 'lua vim.lsp.buf.add_workspace_folder()')
  --nbufmap('<space>wr', vim_cmd 'lua vim.lsp.buf.remove_workspace_folder()')
  --nbufmap('<space>wl', vim_cmd 'lua print(vim.inspect(vim.lsp.buf.list_workspace_folders()))')
  nbufmap('<leader>rn', vim_cmd 'lua vim.lsp.buf.rename()')
  bufmap({'n', 'v'}, '<leader>ca', '<cmd>CodeActions<CR>')
  --nbufmap('<space>e', vim_cmd 'lua vim.lsp.diagnostic.show_line_diagnostics()')
  --nbufmap('<space>q', vim_cmd 'lua vim.lsp.diagnostic.set_loclist()')
  --nbufmap('<space>f', vim_cmd 'ua vim.lsp.buf.formatting()')

  -- Commands
  buf_command("LspRename", function(opt)
    vim.lsp.buf.rename(opt.args ~= "" and opt.args or nil)
  end, { nargs = '?', desc = "Rename the current symbol at the cursor." })

  buf_command("CodeActions", function(_)
    if pcall(require, "fzf-lua.previewer.codeaction") then
      if vim.fn.executable("delta") == 0 then
        vim.notify_once("delta (git-delta) not found. Please install delta to enable preview.", vim.log.levels.WARN)
      end
      -- see config/fzf.lua
      require("fzf-lua").lsp_code_actions {
        silent = true, -- no warning message for vim.ui.select()
      }
    else
      return vim.lsp.buf.code_action()
    end
  end, { nargs = 0, desc = "Code Actions (fzf-lua with preview)." })
  vim.fn.CommandAlias("CA", "CodeActions")

  -- inlay hints (experimental), need to turn it on manually
  if client.server_capabilities.inlayHintProvider and vim.fn.has('nvim-0.10') > 0 then
    local inlay = function(enable)
      if enable == 'toggle' then
        enable = not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
      end
      vim.lsp.inlay_hint.enable(enable, { bufnr = bufnr })
    end
    buf_command("InlayHintsToggle", function(_) inlay('toggle') end,
      { nargs = 0, desc = "Toggle inlay hints."})
    buf_command("ToggleInlayHints", "InlayHintsToggle", {})
    vim.fn.CommandAlias("ToggleInlayHints", "InlayHintsToggle")
    -- Toggling inlay hints: <leader>I or <Ctrl-Alt-Space>
    vim.keymap.set('n', '<leader>I', '<cmd>InlayHintsToggle<CR>', { buffer = true })
    vim.keymap.set('n', '<M-C-Space>', '<cmd>InlayHintsToggle<CR>', { buffer = true })
  end

end

--- Add global keymappings for LSP actions
function M._setup_lsp_keymap()
  vim.cmd [[
    " F3, F12: goto definition
    map  <F12>  gd
    imap <F12>  <ESC>gd
    map  <F3>   <F12>
    imap <F3>   <F12>

    " Shift+F12: show usages/references
    map  <S-F12>  gr
    imap <S-F12>  <ESC>gr
  ]]
end


--- @alias lspserver_name string
--- @alias vim_filetype string

--- List LSP servers that will be automatically installed upon entering filetype for the first time.
--- LSP servers will be installed locally via mason at: ~/.local/share/nvim/mason/packages/
---   true: install on the filetypes of the LSP config (`vim.lsp.config[name].filetypes`)
---   vim_filetype[]: install on the given filetypes only
---   false: never auto-install, and do not auto-enable even if installed
--- Any other LSP server installed via mason (e.g. with :Mason) is also enabled automatically.
--- @type table<lspserver_name, boolean|vim_filetype[]>
local auto_lsp_servers = {
  ['copilot'] = false, -- do not automatically enable copilot; attach to buffers w/ opt-in
  ['basedpyright'] = true,
  ['ruff'] = true, -- Note: ruff_lsp is deprecated, :MasonUninstall ruff-lsp
  ['pyrefly'] = true,
  ['vimls'] = true,
  ['lua_ls'] = true,
  ['bashls'] = true,
  ['ts_ls'] = true,
  ['cssls'] = true,
  ['clangd'] = true,
  ['rust_analyzer'] = true,
  ['gopls'] = true,  -- go lang
  ['texlab'] = true,
  ['yamlls'] = true,
  ['taplo'] = true,  -- toml
  ['jsonls'] = true,
  ['lemminx'] = true,  -- xml
}

--- Get the lspconfig name of a mason package, if the package is an LSP server.
--- Each package spec in the mason registry declares it as `neovim.lspconfig`.
--- @param pkg_spec RegistryPackageSpec
--- @return lspserver_name?
local function get_lspconfig_name(pkg_spec)
  return vim.tbl_get(pkg_spec, 'neovim', 'lspconfig')
end

--- Refresh or force-update mason-registry if needed (e.g. pkgs are missing)
--- and execute the callback *asynchronously*.
local function maybe_refresh_mason_registry_and_then(callback, opts)
  opts = opts or {}
  local mason_registry = require("mason-registry")
  local function _notify(msg, notify_opts)
    return vim.notify_once(msg, vim.log.levels.INFO,
      vim.tbl_deep_extend("force", { title = "config/lsp.lua" }, (notify_opts or {})))
  end

  local should_update = false
  local update_msg = nil
  if opts.force then  -- NOTE: not used anymore (grep with mason_need_refresh)
    should_update, update_msg = true, 'Initializing mason.nvim registry for the first time, please wait a bit until LSP servers are installed.'
  elseif vim.tbl_count(mason_registry.get_all_package_names()) == 0 then
    -- TODO: get_all_package_names() still involves blocking file API, avoid duplicate calls
    should_update, update_msg = true, 'Updating mason.nvim registry ...'
  end

  if should_update then
    _notify(update_msg)
    mason_registry.update(function()
      _notify("Updating mason.nvim registry done.")
      vim.schedule(callback)  -- runs asynchronously
    end)
  else
    vim.schedule(callback)
  end
end

function M._setup_mason()
  -- Mason: LSP Auto installer
  ---@source $VIMPLUG/mason.nvim/lua/mason/settings.lua
  require("mason").setup {
    ui = {
      border = "rounded",
      keymaps = {
        toggle_help = "<F1>",
      }
    },
  }

  -- ensure_installed: Install auto_lsp_servers on demand (FileType)
  maybe_refresh_mason_registry_and_then(M._ensure_mason_installed)
end

--- Install auto_lsp_servers on demand (FileType)
function M._ensure_mason_installed()
  local augroup = vim.api.nvim_create_augroup('mason_autoinstall', { clear = true })
  local registry = require("mason-registry")
  local function notify(msg, level)
    vim.notify(msg, level or vim.log.levels.INFO, { title = "config/lsp" })
  end

  -- Previously from mason-lspconfig, but mason packages now have internal metadata
  local lspconfig_to_package = {}  --- { lspconfig name => mason package name }
  local all_specs = registry.get_all_package_specs() ---@type RegistryPackageSpec[]
  for _, spec in ipairs(all_specs) do
    local lsp_name = get_lspconfig_name(spec)
    if lsp_name then lspconfig_to_package[lsp_name] = spec.name end
  end

  -- Install the LSP server (async);
  -- LSPs will be enabled upon installation, see _setup_lspconfig()
  local install = vim.schedule_wrap(function(lsp_name)
    local pkg = registry.get_package(lspconfig_to_package[lsp_name])
    if pkg:is_installed() or pkg:is_installing() then
      return
    end
    notify(("Installing LSP server: %s"):format(lsp_name))
    pkg:install({}, vim.schedule_wrap(function(success)
      if success then
        notify(("Installed LSP server: %s"):format(lsp_name))
      else
        notify(("Failed to install LSP server: %s. See :Mason and :MasonLog"):format(lsp_name),
          vim.log.levels.ERROR)
      end
    end))
  end)

  ---@param filetypes string[]
  local function has_buffer_of(filetypes)
    return vim.iter(vim.api.nvim_list_bufs()):any(function(buf)
      return vim.bo[buf].buflisted and vim.tbl_contains(filetypes, vim.bo[buf].filetype)
    end)
  end

  for lsp_name, opt in pairs(auto_lsp_servers) do
    local filetypes = opt  ---@type boolean|vim_filetype[]?
    if opt == true then
      filetypes = (vim.lsp.config[lsp_name] or {}).filetypes
    end
    if filetypes == false then
      -- skip, never auto-install
    elseif not lspconfig_to_package[lsp_name] then
      notify(("Unknown LSP server `%s`: not found in the mason registry"):format(lsp_name),
        vim.log.levels.WARN)
    elseif type(filetypes) == 'table' then
      -- Since this works asynchronously, apply on the already opened buffers as well
      if has_buffer_of(filetypes) then
        install(lsp_name)
      else
        vim.api.nvim_create_autocmd('FileType', {
          pattern = filetypes,
          group = augroup,
          desc = ('Auto-install LSP server: %s'):format(lsp_name),
          callback = function() install(lsp_name) end,
          once = true,
        })
      end
    end
  end
end

--- Create the default capabilities to use for LSP server configuration.
---@return lsp.ClientCapabilities
function M.lsp_default_capabilities()
  -- Use default vim.lsp capabilities and apply some tweaks on capabilities.completion for nvim-cmp
  local capabilities = vim.tbl_deep_extend("force",
    vim.lsp.protocol.make_client_capabilities(),
    require('cmp_nvim_lsp').default_capabilities()
  )  --[[@as lsp.ClientCapabilities]]

  -- [Additional capabilities customization]
  -- Without this feature (dynamicRegistration via file watcher) is turned on,
  -- LSP won't be aware of files changed externally. However, we have been disabling it
  -- because of a performance concern: excessive workspace file scanning may freeze the UI.
  -- See https://github.com/neovim/neovim/issues/23291
  -- As of NVIM 0.13 and on macOS (not on Linux), fsevents-based file watcher got much faster
  -- so we can opt in this feature at least for macOS.
  -- See https://github.com/neovim/neovim/pull/41778
  local enable_file_watching = (
    vim.fn.has('mac') > 0 and vim.fn.has('nvim-0.13') > 0
  )
  if not enable_file_watching then
    capabilities.workspace.didChangeWatchedFiles.dynamicRegistration = false
  end
  return capabilities
end

-- Optional and additional LSP setup options other than (common) on_attach, capabilities, etc.
-- see(config): https://github.com/neovim/nvim-lspconfig/blob/master/doc/server_configurations.md
-- see $VIMPLUG/nvim-lspconfig/lua/lspconfig/server_configurations/
---@type table<lspserver_name, false | table | fun():(table|false)>
---@deprecated We will use vim.lsp.config() and per-lsp configuration for nvim 0.11.
---  See the `$DOTVIM/after/lsp/` directory. `lsp/*.lua` files will be sourced at the time
---  vim.lsp.config() is called.
local lsp_setup_opts = {}
M.lsp_setup_opts = lsp_setup_opts

lsp_setup_opts['pyright'] = false  -- deprecated, should never setup
lsp_setup_opts['ruff_lsp'] = false  -- deprecated, should never setup


--- Call vim.lsp.config() for all installed LSP servers with common opts
--- @param lsp_name lspserver_name|'*'
local function setup_lsp(lsp_name)
  if lsp_name == '*' then
    -- Common/base config to be applied and merged to ALL LSPs.
    vim.lsp.config('*', {
      capabilities = M.lsp_default_capabilities(),
    })
    return
  end

  local opts = M.lsp_setup_opts[lsp_name]
  if opts == false then
    -- Explicitly configured to disable this LSP. Stop.
    vim.lsp.enable(lsp_name, false)
    return
  end

  opts = opts or {}
  vim.lsp.config(lsp_name, opts)
  vim.lsp.enable(lsp_name)
end

--- Enable all LSP servers installed via mason, including those installed or uninstalled later
--- (either by auto-install or manually via :Mason), except those disabled in auto_lsp_servers.
---
function M._setup_lspconfig()
  local registry = require('mason-registry')

  ---@param pkg Package
  ---@param enable boolean
  local function on_package(pkg, enable)
    local lsp_name = get_lspconfig_name(pkg.spec)
    if lsp_name == nil or auto_lsp_servers[lsp_name] == false then
      return  -- not an LSP server, or explicitly opted out (e.g. copilot)
    end
    if enable then
      -- Note: No need to manually attach LSP clients to the already existing buffers.
      -- vim.lsp.enable() re-triggers FileType (`doautoall nvim.lsp.enable FileType`) for all
      -- buffers, if called after VimEnter (LspSetup is always fired after VimEnter), so clients
      -- get attached to the existing buffers of matching filetypes.
      setup_lsp(lsp_name)
    else
      -- disable the LSP (upon uninstallation)
      vim.lsp.enable(lsp_name, false)
    end
  end

  setup_lsp('*')
  for _, pkg_name in ipairs(registry.get_installed_package_names()) do
    local ok, pkg = pcall(registry.get_package, pkg_name)
    if ok then  -- may fail if the installed package is gone from the registry
      on_package(pkg, true)
    end
  end

  -- mason.nvim does not enable LSP servers upon (un)installation; do it on our own.
  -- These are registry-wide events, so they also cover packages installed via :Mason.
  registry:on("package:install:success", vim.schedule_wrap(function(pkg) on_package(pkg, true) end))
  registry:on("package:uninstall:success", vim.schedule_wrap(function(pkg) on_package(pkg, false) end))

  -- Use a border for the floating :LspInfo window
  require("lspconfig.ui.windows").default_options.border = 'single'

  -- Add backward-compatible lsp installation related commands
  vim.cmd [[
    command! LspInstallInfo   Mason
    command! LspInfo          checkhealth vim.lsp
  ]]
end

------------------------------------------
--- Inline tab completion, powered by LSP
------------------------------------------
function M._setup_inline_completion()
  if not vim.lsp.inline_completion then  -- requires nvim 0.12+
    return false
  end

  --- :Copilot enable / :Copilot disable (works for current buffer)
  --- NOTE: You might want to do :LspCopilotSignIn for authentication (~/.config/github-copilot)
  --- NOTE: Install copilot language server via :Mason
  vim.api.nvim_create_user_command('Copilot', function(opts)
    local subcmd = opts.args
    local buf = vim.api.nvim_get_current_buf()
    if subcmd == 'enable' then
      vim.lsp.start(vim.lsp.config['copilot'], { bufnr = buf })
      vim.lsp.inline_completion.enable(true, { bufnr = buf })
      vim.notify(('Enabled Copilot LSP for the buffer %d'):format(buf),
        vim.log.levels.INFO, { title = '🤖 Copilot' })
    elseif subcmd == 'disable' then
      vim.lsp.inline_completion.enable(false, { bufnr = buf })
      for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf, name = 'copilot' })) do
        vim.lsp.buf_detach_client(0, client.id)
      end
      vim.notify(('Disabled Copilot LSP for the buffer %d'):format(buf),
        vim.log.levels.INFO, { title = '🤖 Copilot' })
    else
      vim.notify('Usage: :Copilot enable | disable', vim.log.levels.WARN, { title = '🤖 Copilot' })
    end
  end, {
    nargs = 1,
    desc = 'Enable or disable Copilot LSP for the current buffer',
    complete = function(arglead)
      return vim.tbl_filter(function(s)
        return s:find(arglead, 1, true) == 1
      end, { 'enable', 'disable' })
    end,
  })
  vim.fn.CommandAlias('copilot', 'Copilot')

  -- See also (related config)
  -- $DOTVIM/lua/config/statusline.lua: statusline integration
  -- $DOTVIM/lua/config/completion.lua: <Tab> imap
end

-------------------
--- LSP diagnostics
-------------------
function M._setup_diagnostic()
  local icons = {
    [vim.diagnostic.severity.ERROR] = "✘",
    [vim.diagnostic.severity.WARN] = "",
    [vim.diagnostic.severity.INFO] = "",
    [vim.diagnostic.severity.HINT] = "󰌶",
  }

  -- Customize how to show diagnostics:
  -- see https://github.com/neovim/nvim-lspconfig/wiki/UI-customization
  -- see https://github.com/neovim/neovim/pull/16057 for new APIs
  -- see :help vim.diagnostic.config()
  vim.diagnostic.config {
    -- Prioritize high severity more (for sign priority and virtual text order, etc.)
    -- diagnostic signs have a base priority of 10; Error = 13, Warn = 12, Info = 11, etc.
    severity_sort = true,

    signs = {
      text = icons,  -- neovim/neovim#26193 (0.10.0+)
    },

    -- No virtual text (distracting!), show popup window on hover.
    virtual_text = {
      severity = { min = vim.diagnostic.severity.WARN },
      prefix = vim.fn.has('nvim-0.10') > 0 and
        function(diagnostic, i, total)  ---@param diagnostic vim.Diagnostic
          if total ~= nil and total > 4 and i > 4 then
            return i == 4 + 1 and string.format("⋯ (total %s):", total) or ""
          end
          return (icons[diagnostic.severity] or "") .. " "
        end or nil,
    },
    underline = {
      severity = { min = vim.diagnostic.severity.HINT },
    },
    float = {
      source = 'always',
      focusable = true,
      focus = false,
      border = 'single',

      -- Customize how diagnostic message will be shown: show error code.
      ---@param diagnostic vim.Diagnostic
      format = function(diagnostic)
        -- See null-ls.nvim#632, neovim#17222 for how to pick up `code`
        local user_data
        user_data = diagnostic.user_data or {}
        user_data = user_data.lsp or user_data.null_ls or user_data
        local code = (
            -- TODO: symbol is specific to pylint (will be removed)
            ---@diagnostic disable-next-line: undefined-field
            diagnostic.symbol or diagnostic.code or
                user_data.symbol or user_data.code
            )
        if code then
          return string.format("%s (%s)", diagnostic.message, code)
        else return diagnostic.message
        end
      end,
    }
  }

  _G.LspDiagnosticsShowPopup = function()
    return vim.diagnostic.open_float({ bufnr = 0, scope = "cursor" })
  end

  -- Show diagnostics in a pop-up window on hover
  _G.LspDiagnosticsPopupHandler = function()
    local current_cursor = vim.api.nvim_win_get_cursor(0)
    local last_popup_cursor = vim.w.lsp_diagnostics_last_cursor or { nil, nil }

    -- Show the popup diagnostics window,
    -- but only once for the current cursor location (unless moved afterwards).
    if not (current_cursor[1] == last_popup_cursor[1] and current_cursor[2] == last_popup_cursor[2]) then
      vim.w.lsp_diagnostics_last_cursor = current_cursor
      local _, winnr = _G.LspDiagnosticsShowPopup()
      if winnr ~= nil then
        -- opacity/alpha for diagnostics
        vim.wo[winnr].winblend = 20
      end
    end
  end

  vim.cmd [[
    augroup LSPDiagnosticsOnHover
      autocmd!
      autocmd CursorHold *   lua _G.LspDiagnosticsPopupHandler()
    augroup END
  ]]

  -- Redefine signs (:help diagnostic-signs) and highlights (:help diagnostic-highlights)
  -- see vim.diagnostic.config, but we still keep legacy signs because other plugins (neotree, etc.) still use them
  do -- if vim.fn.has('nvim-0.10') == 0 then
    vim.fn.sign_define("DiagnosticSignError",  {text = icons[vim.diagnostic.severity.ERROR], texthl = "DiagnosticSignError"})
    vim.fn.sign_define("DiagnosticSignWarn",   {text = icons[vim.diagnostic.severity.WARN],  texthl = "DiagnosticSignWarn"})
    vim.fn.sign_define("DiagnosticSignInfo",   {text = icons[vim.diagnostic.severity.INFO],  texthl = "DiagnosticSignInfo"})
    vim.fn.sign_define("DiagnosticSignHint",   {text = icons[vim.diagnostic.severity.HINT],  texthl = "DiagnosticSignHint"})
  end
  require('utils.rc_utils').RegisterHighlights(function()
    -- Diagnostic signs
    vim.api.nvim_set_hl(0, "DiagnosticSignError", { fg = "#e6645f", ctermfg = 167 })
    vim.api.nvim_set_hl(0, "DiagnosticSignWarn", { fg = "#b1b14d", ctermfg = 143 })
    vim.api.nvim_set_hl(0, "DiagnosticSignHint", { fg = "#3e6e9e", ctermfg = 75 })

    -- Diagnostic virtual text
    local default_virtualtext = { italic = true, underdashed = true, underline = true, }
    local hl_virt = function(c) return vim.tbl_deep_extend('force', default_virtualtext, c) end
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextError", hl_virt { fg = "#a6242f" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextWarn", hl_virt { fg = "#777744" })
    vim.api.nvim_set_hl(0, "DiagnosticVirtualTextHint", hl_virt { fg = "#555555" })
  end)

  -- Turning on and off diagnostics
  -- Disable default commands, assuming the plugin is always lazy-loaded
  vim.g.toggle_lsp_diagnostics_loaded_install = 1
  require('toggle_lsp_diagnostics').init(vim.diagnostic.config())

  do
    vim.cmd [[
      command! DiagnosticsDisableBuffer       :lua vim.diagnostic.enable(false, { bufnr = 0 })
      command! DiagnosticsEnableBuffer        :lua vim.diagnostic.enable(true, { bufnr = 0 })
      command! DiagnosticsDisableAll          :lua vim.diagnostic.enable(false)
      command! DiagnosticsEnableAll           :lua vim.diagnostic.enable(true)
      command! DiagnosticsVirtualTextToggle   :lua require('toggle_lsp_diagnostics').toggle_diagnostic('virtual_text')
      command! DiagnosticsUnderlineToggle     :lua require('toggle_lsp_diagnostics').toggle_diagnostic('underline')
    ]]
  end
end

--------------------------
--- LSP signature
--------------------------
function M._setup_lsp_signature()
  -- :help lsp_signature-configure
  require('lsp_signature').setup {
    bind = true, -- This is mandatory, otherwise border config won't get registered.
    floating_window = true,
    handler_opts = {
      border = "single",
    },
    zindex = 99, -- <100 so that it does not hide completion popup.
    fix_pos = false, -- Let signature window change its position when needed, see GH-53
    toggle_key = '<M-x>', -- Press <Alt-x> to toggle signature on and off.
  }
end

------------------------------
--- Configs for PeekDefinition
------------------------------

--- Open a floating preview window for a file at a given line, positioned
--- above or below the cursor depending on available screen space, and
--- auto-closes when the cursor moves in the calling buffer.
---@param filepath string  absolute file path to preview
---@param line integer     1-indexed target line to show
---@param opts? { width?: number, height?: number }
---@return snacks.win
_G.preview_floating = function(filepath, line, opts)
  opts = opts or {}
  local caller_buf = vim.api.nvim_get_current_buf()
  local win_width = opts.width or 100
  local win_height = opts.height or 25

  -- Use screenpos to determine how much room is above the cursor, so we can
  -- pick the right side. relative='cursor' is then used for actual positioning
  -- to avoid coordinate-system mismatches with nvim_open_win relative='editor'.
  local cursor_screenrow = vim.fn.screenpos(0, vim.fn.line('.'), 1).row
  local show_above = cursor_screenrow > win_height + 3
  -- With relative='cursor': row is signed offset from cursor (outer window top).
  -- Above: top border at -(height + 2 borders), bottom border at -1 (just above cursor).
  -- Below: top border at +1 (just below cursor).
  local row_opt = show_above and -(win_height + 2) or 1

  return Snacks.win.new({
    file = filepath,
    enter = false,
    focusable = true,
    relative = 'cursor', row = row_opt, col = 0,
    width = win_width, height = win_height,
    border = 'rounded', minimal = false,
    title = ' ' .. vim.fn.fnamemodify(filepath, ':~:.') .. ' ',
    title_pos = 'left',
    wo = {
      number = true,
      cursorline = true,
    },
    zindex = Snacks.win.zindex({ all = true }) + 1,
    on_win = function(self)
      vim.api.nvim_win_call(self.win, function()
        vim.api.nvim_win_set_cursor(self.win, { line, 0 })
        vim.cmd('normal! zz')  -- Show the target line at the center
        vim.wo.winhl = 'Normal:QuickPreview,EndOfBuffer:QuickPreview' -- needs to set here
      end)

      -- Auto-close when the cursor moves or focus leaves the originating window
      vim.api.nvim_create_autocmd({ 'CursorMoved' }, {
        once = true,
        buffer = caller_buf,
        callback = function()
          if vim.api.nvim_get_current_win() == self.win then
            return  -- allow entering the preview window itself
          end
          self:close()
        end,
      })
    end,
  })
end

_G.PeekDefinition = function(lsp_request_method)
  local offset_encoding = (vim.lsp.get_clients({ bufnr = 0 })[1] or {}).offset_encoding or 'utf-16'
  local params = vim.lsp.util.make_position_params(0, offset_encoding)
  local definition_callback = function(_, result, ctx, config)
    -- This handler previews the jump location instead of actually jumping to it
    -- see $VIMRUNTIME/lua/vim/lsp/handlers.lua, function location_handler
    if result == nil or vim.tbl_isempty(result) then
      print("PeekDefinition: " .. "cannot find the definition.")
      return nil
    end

    --- result is of type either Location | LocationLink (or a list of such)
    --- https://microsoft.github.io/language-server-protocol/specification#location
    ---@type lsp.Location | lsp.LocationLink
    local def_result = (function(result)
      -- If there are multiple locations, usually the first entry would be what we are looking for,
      -- but heuristically prefer one that is more "far" (e.g., defined in a different file than requested)
      local requestUri = vim.tbl_get(params, 'textDocument', 'uri')
      table.sort(result, function(e1, e2)
        -- TODO: Consider line number as well to better determine distance.
        local dist1 = (e1.targetUri == requestUri) and 0 or 1
        local dist2 = (e2.targetUri == requestUri) and 0 or 1
        return dist1 > dist2
      end)
      return result[1]
    end)(vim.islist(result) and result or { result })

    -- Peek defintion. Currently, use quickui but a better alternative should be found.
    -- vim.lsp.util.preview_location(result[1])
    local def_uri = def_result.uri or def_result.targetUri
    local def_range = def_result.range or def_result.targetSelectionRange
    _G.preview_floating(vim.uri_to_fname(def_uri), def_range.start.line + 1)
  end

  -- Asynchronous request doesn't work very smoothly, so we use synchronous one with timeout;
  -- return vim.lsp.buf_request(0, 'textDocument/definition', params, definition_callback)
  lsp_request_method = lsp_request_method or 'textDocument/definition'
  local results, err = vim.lsp.buf_request_sync(0, lsp_request_method, params, 1000)
  if results then
    for client_id, result in pairs(results) do
      definition_callback(client_id, result.result)
    end
  else
    vim.notify("PeekDefinition: " .. err, vim.log.levels.ERROR, {title = 'PeekDefinition'})
  end
end

-- Commands and Keymaps for PeekDefinition
function M._define_peek_definition()
  vim.cmd [[
    command! -nargs=0 PeekDefinition      :lua _G.PeekDefinition()
    command! -nargs=0 PreviewDefinition   :PeekDefinition
    " Preview definition.
    nmap <leader>K     <cmd>PeekDefinition<CR>
    nmap <silent> gp   <cmd>lua _G.PeekDefinition()<CR>
    " Preview type definition.
    nmap <silent> gT   <cmd>lua _G.PeekDefinition('textDocument/typeDefinition')<CR>
  ]]

  require("utils.rc_utils").RegisterHighlights(function()
    vim.cmd [[
      hi! QuickPreview guibg=#262d2d
    ]]
  end)

  -- workaround a bug where quickpreview winhighlight (background) is not cleaned up
  -- for the buffer that was opened in the preview window for the first time.
  vim.api.nvim_create_autocmd('BufWinEnter', {
    pattern = '*',
    group = vim.api.nvim_create_augroup('PeekDefinition_quickui_workaround', { clear = true }),
    callback = function()
      local is_floating = vim.api.nvim_win_get_config(0).relative ~= ""
      if is_floating then return end
      for key, value in pairs(vim.opt_local.winhighlight:get()) do
        if value == "QuickPreview" then
          vim.opt_local.winhighlight:remove(key)
        end
      end
    end,
  })
end


-------------
--- LSPstatus
-------------
function M.setup_lsp_status()
  local lsp_status = require('lsp-status')
  lsp_status.config({
    -- Avoid using use emoji-like or full-width characters
    -- because it can often break rendering within tmux and some terminals
    -- See $VIMPLUG/lsp-status.nvim/lua/lsp-status.lua
    indicator_hint = '!',
    status_symbol = ' ',

    -- If true, automatically sets b:lsp_current_function
    -- (no longer used in favor of treesitter + nvim-gps)
    current_function = false,
  })

  -- :LspStatus (command): display lsp status
  vim.cmd [[
  command! -nargs=0 LspStatus   echom v:lua.LspStatus()
  ]]
end

-- LspStatus(): status string for airline
_G.LspStatus = function()
  if #vim.lsp.get_clients({bufnr = 0}) > 0 then
    return require('lsp-status').status()
  end
  return ''
end

-- Other LSP commands
-- :LspDebug, :CodeActions
function M._setup_lsp_commands()
  vim.cmd [[
    command! -nargs=0 LspDebug  :tab drop $HOME/.cache/nvim/lsp.log
  ]]
end

-----------------------------------
--- navic (LSP context)
-----------------------------------
function M.setup_navic()
  ---@diagnostic disable-next-line: missing-fields,param-type-mismatch
  require('nvim-navic').setup {
    -- Use the same separator as lualine.nvim
    separator = '  ',

    lsp = {
      auto_attach = true,

      -- When multiple LSP servers are attached, prefer the first one in this list
      preference = {
        'basedpyright', 'pyrefly', 'ty',  -- python
        'lua_ls', 'emmylua_ls',  -- lua
      },
    }
  }
end

-----------------------------------
--- Fidget.nvim (LSP status widget)
-----------------------------------
function M.setup_fidget()
  -- https://github.com/j-hui/fidget.nvim/blob/main/doc/fidget.md
  -- Note: This will override lsp-status.nvim (progress handlers).
  require("fidget").setup {
    text = {
      --see $VIMPLUG/fidget.nvim/lua/fidget/spinners.lua
      spinner = "zip",
    },
    window = {
      relative = "win",
      blend = 50,
    },
  }
end

----------------
--- trouble.nvim
----------------
function M.setup_trouble()
  require("trouble").setup {
    -- https://github.com/folke/trouble.nvim#setup
    mode = "document_diagnostics",
    auto_preview = false,
  }
end


-- Entrypoint
function M.setup_lsp()
  M._setup_mason()
  M._setup_lspconfig()
  M._setup_diagnostic()
  M._setup_lsp_signature()
  M._setup_lsp_keymap()
  M._setup_lsp_commands()
  M._setup_inline_completion()
  M._define_peek_definition()
end

-- Entrypoint: setup all
function M.setup_all()
  M.setup_lsp()
  M.setup_lsp_status()
  M.setup_navic()
  M.setup_fidget()
  M.setup_trouble()
end


-- Resourcing support
if ... == nil then
  M.setup_all()
end

return M
