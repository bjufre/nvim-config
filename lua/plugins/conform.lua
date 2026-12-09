return {
  "stevearc/conform.nvim",
  enabled = true,
  config = function()
    local web_filetypes = {
      javascript = true,
      javascriptreact = true,
      svelte = true,
      typescript = true,
      typescriptreact = true,
      vue = true,
    }
    local project = require("bjufre.project")

    local function uses_biome(bufnr)
      return project.has_file(bufnr, { "biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc" })
        or project.package_has_key(bufnr, "biome")
        or project.package_has_key(bufnr, "biomejs")
        or project.package_has_dependency(bufnr, "@biomejs/biome")
    end

    local function uses_prettier(bufnr)
      return project.has_file(bufnr, {
        ".prettierrc",
        ".prettierrc.json",
        ".prettierrc.json5",
        ".prettierrc.toml",
        ".prettierrc.yaml",
        ".prettierrc.yml",
        ".prettierrc.js",
        ".prettierrc.cjs",
        ".prettierrc.mjs",
        "prettier.config.js",
        "prettier.config.cjs",
        "prettier.config.mjs",
      }) or project.package_has_key(bufnr, "prettier") or project.package_has_dependency(bufnr, "prettier")
    end

    local function web_formatters(bufnr)
      if uses_biome(bufnr) then
        return { "biome" }
      end

      if uses_prettier(bufnr) then
        return { "prettier" }
      end

      return {}
    end

    require("conform").setup({
      format_on_save = function(bufnr)
        -- Disable with a global or buffer-local variable
        if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
          return
        end

        -- Do not add timeout to Ruby files since Rubocop might take a while...
        if vim.bo[bufnr].filetype == "ruby" then
          return { lsp_format = "fallback" }
        end

        if web_filetypes[vim.bo[bufnr].filetype] then
          return { timeout_ms = 1000, lsp_format = "never" }
        end

        return { timeout_ms = 1000, lsp_format = "fallback" }
      end,
      formatters = {
        rubocop = {
          args = {
            -- "--server",
            "-A",
            "--stderr",
            "--force-exclusion",
            "--stdin",
            "$FILENAME",
          },
        },
      },
      formatters_by_ft = {
        elixir = { "mix" },
        heex = { "mix" },
        eelixir = { "mix" },
        gleam = { "gleam" },

        lua = { "stylua" },
        toml = { "taplo" },
        ruby = { "rubocop" },
        eruby = { "erb-formatter" },

        vue = web_formatters,
        svelte = web_formatters,
        javascript = web_formatters,
        javascriptreact = web_formatters,
        typescript = web_formatters,
        typescriptreact = web_formatters,
        rust = { "rustfmt" },
        -- This will run in all files
        ["*"] = { "trim_whitespace" },
      },
    })

    vim.api.nvim_create_user_command("FormatDisable", function(args)
      if args.bang then
        -- FormatDisable! will disable formatting just for this buffer
        vim.b.disable_autoformat = true
      else
        vim.g.disable_autoformat = true
      end
    end, {
      desc = "Disable autoformat-on-save",
      bang = true,
    })
    vim.api.nvim_create_user_command("FormatEnable", function()
      vim.b.disable_autoformat = false
      vim.g.disable_autoformat = false
    end, {
      desc = "Re-enable autoformat-on-save",
    })
  end,
}
