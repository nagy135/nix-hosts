local wk = require("which-key")

wk.add({
  { "<leader>c", group = vim.fn.has("nvim-0.13") == 1 and "[C]ursor / Code" or "[C]ode" },
  { "<leader>d", group = "[D]ocument" },
  { "<leader>r", group = "[R]ename" },
  { "<leader>s", group = "[S]earch" },
  { "<leader>w", group = "[W]orkspace" },
  { "<leader>t", group = "[T]oggle" },
  { "<leader>g", group = "[G]it", mode = { "n", "v" } },
  { "<leader>gh", group = "Git [H]unk", mode = { "n", "v" } },
})
