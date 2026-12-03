--- GitHub Copilot の候補は手動トリガー (`<C-g>c`) でのみ表示する
--- @type boolean
local copilot_manual = false

--- Copilot は prose でも候補を返すため、ドキュメント系では quota を無駄に消費する。
--- 初期値では Markdown / plaintext などの文書系をサジェスト対象から外す。
--- キーは 'filetype' と拡張子の両方を見る。
--- `vim.g.copilot_disable_filetypes` で追加 / 解除できる (lua/config/local.lua 参照)
--- @type table<string, boolean>
local default_copilot_disable_filetypes = {
  -- Markdown 系
  markdown = true,
  mdx = true,
  rmd = true,
  pandoc = true,
  -- plaintext / 組み込みヘルプ
  text = true,
  plaintext = true,
  help = true,
  man = true,
  -- その他のマークアップ
  rst = true,
  asciidoc = true,
  tex = true,
  latex = true,
  org = true,
  -- メモ・ログ
  gitcommit = true,
  gitrebase = true,
  hgcommit = true,
  log = true,
  -- 拡張子 ('filetype' が付かないファイル用)
  md = true,
  txt = true,
  adoc = true,
}

--- 初期値と `vim.g.copilot_disable_filetypes` を重ねた一覧
--- @return table<string, boolean>
local function copilot_disable_map()
  return vim.tbl_extend("force", default_copilot_disable_filetypes, vim.g.copilot_disable_filetypes or {})
end

--- 現在のバッファが copilot のサジェスト対象外かどうか
--- @return boolean
local function copilot_disabled()
  local disabled = copilot_disable_map()

  -- `yaml.gotexttmpl` のような複合 filetype は先頭だけ見る
  local ft = vim.bo.filetype:match("^[^.]+") or ""
  local ext = vim.fn.expand("%:e"):lower()

  -- `false` を明示したキーは初期値を解除して有効にする
  if disabled[ft] == false or (ext ~= "" and disabled[ext] == false) then return false end

  return disabled[ft] == true or (ext ~= "" and disabled[ext] == true)
end

--- copilot の候補だけでメニューを開く
--- @param cmp blink.cmp.Config
--- @return boolean
local function show_copilot(cmp)
  if copilot_disabled() then
    vim.notify("Copilot: この filetype ではサジェストを無効化しています", vim.log.levels.INFO, { title = "Copilot" })
    return false
  end

  copilot_manual = true
  return cmp.show({ providers = { "copilot" }, initial_selected_item_idx = 1 })
end

return {
  {
    "saghen/blink.cmp",
    opts = {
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

        -- copilot のサジェストを明示的に取得する
        ["<C-g>c"] = { show_copilot },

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
  },

  {
    "saghen/blink.cmp",
    --- `lazyvim.plugins.extras.ai.copilot` は copilot を `sources.default` に追加して
    --- 打鍵中に自動でリクエストする。ここではそれを外し、手動トリガーしたときだけ
    --- 候補が出るようにする。
    --- @param opts blink.cmp.Config
    opts = function(_, opts)
      local default = opts.sources.default
      if type(default) == "table" then
        for i = #default, 1, -1 do
          if default[i] == "copilot" then table.remove(default, i) end
        end
      end

      opts.sources.providers = opts.sources.providers or {}
      opts.sources.providers.copilot = vim.tbl_deep_extend("force", opts.sources.providers.copilot or {}, {
        -- メニューに copilot 候補を載せるのは `show_copilot()` 以降だけ
        -- 対象外の filetype / 拡張子では手動トリガーでも空になる
        enabled = function() return copilot_manual and not copilot_disabled() end,

        -- quota 調整用。`max_completions` を下げると候補の循環取得 (next/prev) を減らせる
        max_completions = vim.g.copilot_max_completions or 3,
        -- 打鍵中の再リクエスト間隔。上げると要求回数が減る (体感が遅れる)
        debounce = vim.g.copilot_debounce or 200,
      })
    end,
  },
}
