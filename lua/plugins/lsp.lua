return {
  {
    "neovim/nvim-lspconfig",
    dependencies = {
      {
        -- `lazydev` configures Lua LSP for your Neovim config, runtime and plugins
        -- used for completion, annotations and signatures of Neovim apis
        "folke/lazydev.nvim",
        ft = "lua",
        opts = {
          library = {
            "nvim-dap-ui",
            -- Load luvit types when the `vim.uv` word is found
            { path = "luvit-meta/library", words = { "vim%.uv" } },
            { path = "/usr/share/awesome/lib/", words = { "awesome" } },
          },
        },
      },
      { "Bilal2453/luvit-meta", lazy = true },
      {
        "williamboman/mason.nvim",
        build = ":MasonUpdate",
        cmd = "Mason",
        opts = {
          ui = {
            icons = {
              package_installed = "✓",
              package_pending = "➜",
              package_uninstalled = "✗",
            },
          },
        },
      },
      "williamboman/mason-lspconfig.nvim",

      { "j-hui/fidget.nvim", opts = {} },
      { "https://git.sr.ht/~whynothugo/lsp_lines.nvim" },

      -- Autoformatting
      "stevearc/conform.nvim",

      -- Schema information
      "b0o/SchemaStore.nvim",
      -- { dir = "~/plugins/ocaml.nvim" },
    },
    config = function()
      local capabilities = vim.lsp.protocol.make_client_capabilities()
      local has_blink, blink = pcall(require, "blink.cmp")
      if has_blink then
        capabilities = blink.get_lsp_capabilities(nil, true)
      end

      capabilities.workspace = capabilities.workspace or {}
      capabilities.workspace.fileOperations = {
        didCreate = true,
        didDelete = true,
        didRename = true,
        willCreate = true,
        willDelete = true,
        willRename = true,
      }

      local env = require("bjufre.env")
      local project = require("bjufre.project")

      local function uses_biome(bufnr)
        return project.has_file(bufnr, { "biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc" })
          or project.package_has_key(bufnr, "biome")
          or project.package_has_key(bufnr, "biomejs")
          or project.package_has_dependency(bufnr, "@biomejs/biome")
      end

      local function uses_eslint(bufnr)
        return project.has_file(bufnr, {
          "eslint.config.js",
          "eslint.config.mjs",
          "eslint.config.cjs",
          "eslint.config.ts",
          "eslint.config.mts",
          "eslint.config.cts",
          ".eslintrc",
          ".eslintrc.js",
          ".eslintrc.cjs",
          ".eslintrc.json",
          ".eslintrc.yaml",
          ".eslintrc.yml",
        }) or project.package_has_key(bufnr, "eslintConfig") or project.package_has_dependency(bufnr, "eslint")
      end

      local vue_language_server_path = vim.fn.stdpath("data")
        .. "/mason/packages/vue-language-server/node_modules/@vue/language-server"
      local tsserver_filetypes = { "typescript", "javascript", "javascriptreact", "typescriptreact", "vue" }

      local vue_plugin = {
        name = "@vue/typescript-plugin",
        location = vue_language_server_path,
        enableForWorkspaceTypeScriptVersions = true,
        languages = { "vue" },
        configNamespace = "typescript",
      }

      local eslint_base_config = vim.lsp.config.eslint or {}
      local eslint_base_on_attach = eslint_base_config.on_attach
      local default_log_message_handler = vim.lsp.handlers["window/logMessage"]

      local servers = {
        bashls = true,
        gopls = {
          settings = {
            gopls = {
              hints = {
                assignVariableTypes = true,
                compositeLiteralFields = true,
                compositeLiteralTypes = true,
                constantValues = true,
                functionTypeParameters = true,
                parameterNames = true,
                rangeVariableTypes = true,
              },
            },
          },
        },
        glsl_analyzer = true,
        lua_ls = {
          cmd = { "lua-language-server" },
          -- capability_overrides = {
          --   semanticTokensProvider = vim.NIL,
          -- },
        },
        rust_analyzer = true,
        -- svelte = true,
        templ = true,
        taplo = true,
        intelephense = {
          settings = {
            intelephense = {
              format = {
                braces = "k&r",
              },
            },
          },
        },

        -- Enabled biome formatting, turn off all the other ones generally
        biome = true,
        astro = true,
        vue_ls = env.with_node_path({
          on_init = function(client)
            local retries = 0

            local function notify_response(id, body)
              client:notify("tsserver/response", { { id, body } })
            end

            local function typescript_handler(_, result, context)
              if type(result) ~= "table" then
                return
              end

              local request = result[1]
              if type(request) ~= "table" then
                return
              end

              local id = request[1]
              local command = request[2]
              local payload = request[3]

              if command == "setContext" then
                notify_response(id, nil)
                return
              end

              local ts_client = vim.lsp.get_clients({ bufnr = context.bufnr, name = "vtsls" })[1]
              if ts_client == nil then
                if retries <= 10 then
                  retries = retries + 1
                  vim.defer_fn(function()
                    typescript_handler(_, result, context)
                  end, 100)
                else
                  notify_response(id, nil)
                  vim.notify("Could not find `vtsls` lsp client required by `vue_ls`.", vim.log.levels.ERROR)
                end
                return
              end

              ts_client:exec_cmd({
                title = "vue_request_forward",
                command = "typescript.tsserverRequest",
                arguments = { command, payload },
              }, { bufnr = context.bufnr }, function(_, response)
                notify_response(id, response and response.body)
              end)
            end

            client.handlers["tsserver/request"] = typescript_handler
          end,
          capability_overrides = {
            documentFormattingProvider = false,
            documentRangeFormattingProvider = false,
          },
        }),
        eslint = env.with_node_path({
          settings = {
            workingDirectory = { mode = "auto" },
            codeActionOnSave = {
              enable = false,
              mode = "all",
            },
            format = false,
          },
          on_attach = function(client, bufnr)
            if eslint_base_on_attach ~= nil then
              eslint_base_on_attach(client, bufnr)
            end

            if not uses_eslint(bufnr) or uses_biome(bufnr) then
              return
            end

            vim.api.nvim_create_autocmd("BufWritePre", {
              buffer = bufnr,
              callback = function()
                vim.cmd("silent! LspEslintFixAll")
              end,
            })
          end,
        }),
        vtsls = env.with_node_path({
          settings = {
            javascript = {
              inlayHints = {
                enumMemberValues = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                parameterNames = { enabled = "literals" },
                parameterTypes = { enabled = true },
                propertyDeclarationTypes = { enabled = true },
                variableTypes = { enabled = false },
              },
              preferences = {
                includePackageJsonAutoImports = "auto",
                preferGoToSourceDefinition = true,
              },
              suggest = {
                completeFunctionCalls = true,
              },
              updateImportsOnFileMove = {
                enabled = "always",
              },
            },
            typescript = {
              inlayHints = {
                enumMemberValues = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                parameterNames = { enabled = "literals" },
                parameterTypes = { enabled = true },
                propertyDeclarationTypes = { enabled = true },
                variableTypes = { enabled = false },
              },
              preferences = {
                includePackageJsonAutoImports = "auto",
                preferGoToSourceDefinition = true,
              },
              suggest = {
                completeFunctionCalls = true,
              },
              updateImportsOnFileMove = {
                enabled = "always",
              },
            },
            vtsls = {
              autoUseWorkspaceTsdk = true,
              tsserver = {
                globalPlugins = {
                  vue_plugin,
                },
              },
            },
          },
          filetypes = tsserver_filetypes,
          commands = {
            setContext = function() end,
          },
          handlers = {
            ["window/logMessage"] = function(err, result, context, config)
              if result ~= nil and result.message == "Command setContext not found" then
                return
              end

              if default_log_message_handler ~= nil then
                return default_log_message_handler(err, result, context, config)
              end
            end,
          },
          capability_overrides = {
            documentFormattingProvider = false,
            documentRangeFormattingProvider = false,
          },
        }),

        jsonls = {
          capability_overrides = {
            documentFormattingProvider = false,
          },
          settings = {
            json = {
              schemas = require("schemastore").json.schemas(),
              validate = { enable = true },
            },
          },
        },

        -- cssls = {
        --   capability_overrides = {
        --     documentFormattingProvider = false,
        --   },
        -- },

        yamlls = {
          settings = {
            yaml = {
              schemaStore = {
                enable = false,
                url = "",
              },
              -- schemas = require("schemastore").yaml.schemas(),
            },
          },
        },

        gleam = {
          manual_install = true,
        },

        -- TODO: Move to `expert` the official LSP server
        elixirls = {
          cmd = { "/Users/bj/.local/share/nvim/mason/bin/elixir-ls" },
          root_markers = { "mix.exs" },
        },

        tailwindcss = env.with_node_path({
          init_options = {
            userLanguages = {
              elixir = "phoenix-heex",
              eruby = "erb",
              heex = "phoenix-heex",
            },
          },
          filetypes = {
            "html",
            "css",
            "scss",
            "javascript",
            "javascriptreact",
            "typescript",
            "typescriptreact",
            "vue",
            "svelte",
            "ocaml.mlx",
          },
          settings = {
            tailwindCSS = {
              experimental = {
                classRegex = {
                  [[class: "([^"]*)]],
                  [[className="([^"]*)]],
                },
              },
              includeLanguages = {
                ["ocaml.mlx"] = "html",
              },
            },
          },
        }),
      }

      -- require("ocaml").setup()

      local servers_to_install = vim.tbl_filter(function(key)
        local t = servers[key]
        if type(t) == "table" then
          return not t.manual_install
        else
          return t
        end
      end, vim.tbl_keys(servers))

      local lsp_servers_to_install = vim.list_extend({
        "html",
        "cssls",
        "ruby_lsp",
        "dockerls",
        "sqlls",
      }, servers_to_install)

      require("mason-lspconfig").setup({
        ensure_installed = lsp_servers_to_install,
        automatic_enable = false,
      })

      local mr = require("mason-registry")
      local non_lsp_tools = {
        "stylua",
        "prettier",
        "erb-formatter",
        "delve",
      }

      mr.refresh(function()
        for _, tool in ipairs(non_lsp_tools) do
          local ok, pkg = pcall(mr.get_package, tool)
          if ok and not pkg:is_installed() then
            pkg:install()
          end
        end
      end)

      -- Set global capabilities for all LSP servers
      vim.lsp.config("*", {
        capabilities = capabilities,
      })

      -- Configure and enable each LSP server
      for name, config in pairs(servers) do
        if config == true then
          config = {}
        end

        -- Only call vim.lsp.config if there are server-specific settings
        if next(config) ~= nil then
          -- Remove manual_install flag as it's not an LSP config field
          local lsp_config = vim.tbl_deep_extend("force", {}, config)
          lsp_config.manual_install = nil
          lsp_config.capability_overrides = nil
          vim.lsp.config(name, lsp_config)
        end

        vim.lsp.enable(name)
      end

      local disable_semantic_tokens = {
        -- lua = true,
      }

      -- vim.api.nvim_create_autocmd("CursorHold", {
      --   callback = function(_args)
      --     vim.diagnostic.open_float({ scope = "line" })
      --   end,
      -- })

      vim.api.nvim_create_autocmd("LspAttach", {
        callback = function(args)
          local bufnr = args.buf
          local client = vim.lsp.get_client_by_id(args.data.client_id)
          if client == nil then
            return
          end

          local settings = servers[client.name]
          if type(settings) ~= "table" then
            settings = {}
          end

          local builtin = require("telescope.builtin")
          local filetype = vim.bo[bufnr].filetype

          vim.opt_local.omnifunc = "v:lua.vim.lsp.omnifunc"
          vim.keymap.set("n", "gd", builtin.lsp_definitions, { buffer = 0 })
          vim.keymap.set("n", "gr", builtin.lsp_references, { buffer = 0 })
          vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buffer = 0 })
          vim.keymap.set("n", "gT", vim.lsp.buf.type_definition, { buffer = 0 })
          vim.keymap.set("n", "K", vim.lsp.buf.hover, { buffer = 0 })
          vim.keymap.set("n", "D", function()
            vim.diagnostic.open_float({ scope = "line" })
          end, { buffer = 0 })
          vim.keymap.set("n", "T", function()
            vim.lsp.buf.definition()
          end, { buffer = 0 })

          vim.keymap.set("n", "<space>cr", vim.lsp.buf.rename, { buffer = 0 })
          vim.keymap.set("n", "<space>ca", vim.lsp.buf.code_action, { buffer = 0 })
          vim.keymap.set("n", "<space>ds", builtin.lsp_document_symbols, { buffer = 0 })
          vim.keymap.set("n", "<space>dd", function()
            builtin.diagnostics({ root_dir = true })
          end, { buffer = 0 })

          if client.server_capabilities.inlayHintProvider ~= nil and vim.lsp.inlay_hint ~= nil then
            vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
            vim.keymap.set("n", "<space>uh", function()
              local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr })
              vim.lsp.inlay_hint.enable(not enabled, { bufnr = bufnr })
            end, { buffer = 0, desc = "Toggle inlay hints" })
          end

          if vim.tbl_contains(tsserver_filetypes, filetype) then
            vim.keymap.set("n", "<space>co", function()
              vim.lsp.buf.code_action({
                apply = true,
                context = {
                  only = { "source.organizeImports" },
                  diagnostics = {},
                },
              })
            end, { buffer = 0, desc = "Organize imports" })

            vim.keymap.set("n", "<space>cS", function()
              vim.lsp.buf.code_action({
                context = {
                  only = { "source" },
                  diagnostics = {},
                },
              })
            end, { buffer = 0, desc = "Source actions" })
          end

          if disable_semantic_tokens[filetype] then
            client.server_capabilities.semanticTokensProvider = nil
          end

          -- Override server capabilities
          if settings.capability_overrides then
            for k, v in pairs(settings.capability_overrides) do
              if v == vim.NIL then
                ---@diagnostic disable-next-line: cast-local-type
                v = nil
              end

              client.server_capabilities[k] = v
            end
          end
        end,
      })

      vim.diagnostic.config({ virtual_text = true, virtual_lines = false })
    end,
  },
}
