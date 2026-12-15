return {
  "saghen/blink.cmp",
  opts = {
    sources = {
      providers = {
        -- 補完候補の優先順位: snippets > copilot > lsp > path > buffer
        snippets = {
          score_offset = 200,
        },
        copilot = {
          score_offset = 100,
          enabled = function()
            return not vim.tbl_contains(vim.g.copilot_cmp_disabled_filetypes or {}, vim.bo.filetype)
          end,
        },
        lsp = {
          score_offset = 50,
        },
        path = {
          score_offset = 0,
        },
        buffer = {
          score_offset = -10,
        },
      },
    },
    completion = {
      list = {
        selection = {
          auto_insert = false,
        },
      },
    },
    keymap = {
      -- https://cmp.saghen.dev/configuration/keymap.html#presets
      -- preset = "enter",
      ["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
      ["<C-e>"] = { "hide", "fallback" },
      ["<S-CR>"] = { "accept", "fallback" },

      ["<Tab>"] = { "snippet_forward", "fallback" },
      ["<S-Tab>"] = { "snippet_backward", "fallback" },

      ["<Up>"] = { "select_prev", "fallback" },
      ["<Down>"] = { "select_next", "fallback" },
      ["<C-p>"] = { "select_prev", "fallback_to_mappings" },
      ["<C-n>"] = { "select_next", "fallback_to_mappings" },

      ["<C-b>"] = { "scroll_documentation_up", "fallback" },
      ["<C-f>"] = { "scroll_documentation_down", "fallback" },

      ["<C-k>"] = { "show_signature", "hide_signature", "fallback" },
    },
  },
}
