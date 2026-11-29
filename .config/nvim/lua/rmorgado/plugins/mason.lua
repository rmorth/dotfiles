return {
  "williamboman/mason.nvim",
  dependencies = {
    'williamboman/mason-lspconfig.nvim',
    'neovim/nvim-lspconfig',
    'hrsh7th/cmp-nvim-lsp',
  },
  build = function()
    pcall(vim.cmd, "MasonUpdate")
  end,
  config = function()
    local capabilities = require('cmp_nvim_lsp').default_capabilities()
    local lspconfig = require('lspconfig')
    local utils = require('lspconfig.util')

    require("mason").setup({})

    vim.lsp.config("astro", {
      init_options = {
        typescript = {
          tsdk = vim.fs.joinpath(
            vim.fn.getcwd(),
            "node_modules",
            "typescript",
            "lib"
          ),
        },
      },
    })

    require("mason-lspconfig").setup({
      ensure_installed = {
        "clangd",        -- C/C++
        "gopls",         -- Go
        "lua_ls",        -- Lua
        "pyright",       -- Python
        "rust_analyzer", -- Rust
        "bashls",        -- Shell scripting
        "astro",         -- Astro (blog)
        "ts_ls",         -- Typescript
      },
      handlers = {
        function(server_name)
          lspconfig[server_name].setup({
            capabilities = capabilities,
          })
        end,
      }
    })
  end
}
