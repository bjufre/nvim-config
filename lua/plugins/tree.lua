return {
  "nvim-tree/nvim-tree.lua",
  dependencies = {
    "nvim-tree/nvim-web-devicons",
  },
  enabled = true,
  lazy = false,
  keys = {
    { "<leader>tf", "<cmd>NvimTreeFindFile<cr>", desc = "Find File in File Tree" },
    { "<leader>te", "<cmd>NvimTreeToggle<cr>", desc = "Toggle File Tree" },
  },
  opts = {
    filters = {
      custom = { ".git", "node_modules", ".vscode" },
      dotfiles = true,
    },
    git = {},
    view = {
      adaptive_size = true,
      float = {
        enable = false,
      },
    },
  },
}
