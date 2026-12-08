local wezterm = require("wezterm")
local act = wezterm.action
local actions = require("actions")

local herdr_prefix = "\x06" -- Ctrl-f
local tmux_prefix = "\x06" -- Ctrl-f
local zellij_prefix = "\x1b" -- Alt

--- @param prefix string
--- @param key string
--- @return wezterm.Action
local function send_char_with_prefix(prefix, char)
	return act.SendString(prefix .. char)
end

--- @param key string
--- @param mods string?
--- @param prefix string?
--- @return wezterm.Action
local function send_key_fallback_tty(key, mods, prefix)
	if type(prefix) == "nil" then
		return act.SendKey({ key = key, mods = mods })
	end

	return act.Multiple({
		act.SendString(prefix),
		act.SendKey({ key = key, mods = mods }),
	})
end

--- @param key string
--- @param mods string?
--- @return wezterm.Action
local function send_key_fallback_tmux(key, mods)
	local prefix = nil
	if string.find(mods or "", "LEADER") then
		prefix = tmux_prefix
	end

	return send_key_fallback_tty(key, mods, prefix)
end

--- @param window wezterm.Window
--- @param pane wezterm.Pane
--- @param map table<string, wezterm.Action>
local function handle_action(window, pane, map)
	local vars = pane:get_user_vars()

	local function fallback()
		wezterm.log_info("No action defined for this keybinding in the current context")
	end

	local action_callback = map["default"] or fallback

	if not vars then
		window:perform_action(action_callback, pane)
		return
	end

	if vars["WEZTERM_IN_TMUX"] == "1" and map["tmux"] then
		action_callback = map["tmux"]
	elseif vars["IN_ZELLIJ"] == "1" and map["zellij"] then
		action_callback = map["zellij"]
	elseif vars["TMUX_IN_HERDR"] == "1" and map["herdr"] then
		action_callback = map["herdr"]
	end

	window:perform_action(action_callback, pane)
end

---prefixキーが押されるとき、特定のtty環境下ではそこにfallbackする
---@param key string
---@param mods? string
---@param action wezterm.Action
---@param action_overrides? table<"herdr"|"tmux"|"zellij", wezterm.Action|nil>
local function key_prefixed(key, mods, action, action_overrides)
	local field_action = action
	local overrides = action_overrides or {}

	field_action = wezterm.action_callback(function(win, pane)
		handle_action(win, pane, {
			default = action,
			herdr = overrides.herdr or send_char_with_prefix(herdr_prefix, key),
			tmux = overrides.tmux or send_char_with_prefix(tmux_prefix, key),
			zellij = overrides.zellij or send_char_with_prefix(zellij_prefix, key),
		})
	end)

	local item = {
		key = key,
		mods = mods,
		action = field_action,
	}

	return item
end

local function apply(config)
	config.leader = { key = "f", mods = "CTRL", timeout_milliseconds = 2000 }

	config.keys = {
		key_prefixed("d", "LEADER", act.Nop),
		key_prefixed("%", "LEADER|SHIFT", act.SplitHorizontal({ domain = "CurrentPaneDomain" })),
		key_prefixed('"', "LEADER|SHIFT", act.SplitVertical({ domain = "CurrentPaneDomain" })),
		{ key = "Tab", mods = "CTRL", action = act.ActivateTabRelative(1) },
		{ key = "Tab", mods = "SHIFT|CTRL", action = act.ActivateTabRelative(-1) },
		key_prefixed("z", "LEADER", act.TogglePaneZoomState),
		key_prefixed("x", "LEADER", act.CloseCurrentPane({ confirm = true })),
		key_prefixed("h", "LEADER", act.ActivatePaneDirection("Left")),
		key_prefixed("j", "LEADER", act.ActivatePaneDirection("Down")),
		key_prefixed("k", "LEADER", act.ActivatePaneDirection("Up")),
		key_prefixed("l", "LEADER", act.ActivatePaneDirection("Right")),
		{
			key = "LeftArrow",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(win, pane)
				handle_action(win, pane, {
					default = act.AdjustPaneSize({ "Left", 5 }),
					tmux = send_key_fallback_tmux("LeftArrow", "CTRL"),
				})
			end),
		},
		{
			key = "DownArrow",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(win, pane)
				handle_action(win, pane, {
					default = act.AdjustPaneSize({ "Down", 5 }),
					tmux = send_key_fallback_tmux("DownArrow", "CTRL"),
				})
			end),
		},
		{
			key = "UpArrow",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(win, pane)
				handle_action(win, pane, {
					default = act.AdjustPaneSize({ "Up", 5 }),
					tmux = send_key_fallback_tmux("UpArrow", "CTRL"),
				})
			end),
		},
		{
			key = "RightArrow",
			mods = "LEADER|CTRL",
			action = wezterm.action_callback(function(win, pane)
				handle_action(win, pane, {
					default = act.AdjustPaneSize({ "Right", 5 }),
					tmux = send_key_fallback_tmux("RightArrow", "CTRL"),
				})
			end),
		},
		key_prefixed("t", "LEADER", act.SpawnTab("CurrentPaneDomain")),
		key_prefixed("w", "LEADER", act.CloseCurrentTab({ confirm = true })),
		key_prefixed("[", "LEADER", act.ActivateTabRelative(-1)),
		key_prefixed("]", "LEADER", act.ActivateTabRelative(1)),
		key_prefixed("{", "LEADER|SHIFT", act.RotatePanes("CounterClockwise")),
		key_prefixed("}", "LEADER|SHIFT", act.RotatePanes("Clockwise")),

		{ key = "Enter", mods = "ALT", action = act.ToggleFullScreen },

		key_prefixed(
			"s",
			"LEADER",
			act.ShowLauncherArgs({
				-- flags = "FUZZY|WORKSPACES",
				flags = "WORKSPACES",
			})
		),

		-- Rename workspace
		key_prefixed(
			"$",
			"LEADER|SHIFT",
			act.PromptInputLine({
				description = "(wezterm) Set workspace title:",
				action = wezterm.action_callback(function(_, _, line)
					if line then
						wezterm.mux.rename_workspace(wezterm.mux.get_active_workspace(), line)
					end
				end),
			})
		),

		--   { key = '!', mods = 'CTRL', action = act.ActivateTab(0) },
		--   { key = '!', mods = 'SHIFT|CTRL', action = act.ActivateTab(0) },
		--   { key = '\"', mods = 'ALT|CTRL', action = act.SplitVertical{ domain =  'CurrentPaneDomain' } },
		--   { key = '\"', mods = 'SHIFT|ALT|CTRL', action = act.SplitVertical{ domain =  'CurrentPaneDomain' } },
		--   { key = '#', mods = 'CTRL', action = act.ActivateTab(2) },
		--   { key = '#', mods = 'SHIFT|CTRL', action = act.ActivateTab(2) },
		--   { key = '$', mods = 'CTRL', action = act.ActivateTab(3) },
		--   { key = '$', mods = 'SHIFT|CTRL', action = act.ActivateTab(3) },
		--   { key = '%', mods = 'CTRL', action = act.ActivateTab(4) },
		--   { key = '%', mods = 'SHIFT|CTRL', action = act.ActivateTab(4) },
		--   { key = '%', mods = 'ALT|CTRL', action = act.SplitHorizontal{ domain =  'CurrentPaneDomain' } },
		--   { key = '%', mods = 'SHIFT|ALT|CTRL', action = act.SplitHorizontal{ domain =  'CurrentPaneDomain' } },
		--   { key = '&', mods = 'CTRL', action = act.ActivateTab(6) },
		--   { key = '&', mods = 'SHIFT|CTRL', action = act.ActivateTab(6) },
		--   { key = '\'', mods = 'SHIFT|ALT|CTRL', action = act.SplitVertical{ domain =  'CurrentPaneDomain' } },
		--   { key = '(', mods = 'CTRL', action = act.ActivateTab(-1) },
		--   { key = '(', mods = 'SHIFT|CTRL', action = act.ActivateTab(-1) },
		--   { key = ')', mods = 'CTRL', action = act.ResetFontSize },
		--   { key = ')', mods = 'SHIFT|CTRL', action = act.ResetFontSize },
		--   { key = '*', mods = 'CTRL', action = act.ActivateTab(7) },
		--   { key = '*', mods = 'SHIFT|CTRL', action = act.ActivateTab(7) },
		--   { key = '+', mods = 'CTRL', action = act.IncreaseFontSize },
		--   { key = '+', mods = 'SHIFT|CTRL', action = act.IncreaseFontSize },
		--   { key = '-', mods = 'CTRL', action = act.DecreaseFontSize },
		--   { key = '-', mods = 'SHIFT|CTRL', action = act.DecreaseFontSize },
		--   { key = '-', mods = 'SUPER', action = act.DecreaseFontSize },
		--   { key = '0', mods = 'CTRL', action = act.ResetFontSize },
		--   { key = '0', mods = 'SHIFT|CTRL', action = act.ResetFontSize },
		--   { key = '0', mods = 'SUPER', action = act.ResetFontSize },
		--   { key = '1', mods = 'SHIFT|CTRL', action = act.ActivateTab(0) },
		--   { key = '1', mods = 'SUPER', action = act.ActivateTab(0) },
		--   { key = '2', mods = 'SHIFT|CTRL', action = act.ActivateTab(1) },
		--   { key = '2', mods = 'SUPER', action = act.ActivateTab(1) },
		--   { key = '3', mods = 'SHIFT|CTRL', action = act.ActivateTab(2) },
		--   { key = '3', mods = 'SUPER', action = act.ActivateTab(2) },
		--   { key = '4', mods = 'SHIFT|CTRL', action = act.ActivateTab(3) },
		--   { key = '4', mods = 'SUPER', action = act.ActivateTab(3) },
		--   { key = '5', mods = 'SHIFT|CTRL', action = act.ActivateTab(4) },
		--   { key = '5', mods = 'SHIFT|ALT|CTRL', action = act.SplitHorizontal{ domain =  'CurrentPaneDomain' } },
		--   { key = '5', mods = 'SUPER', action = act.ActivateTab(4) },
		--   { key = '6', mods = 'SHIFT|CTRL', action = act.ActivateTab(5) },
		--   { key = '6', mods = 'SUPER', action = act.ActivateTab(5) },
		--   { key = '7', mods = 'SHIFT|CTRL', action = act.ActivateTab(6) },
		--   { key = '7', mods = 'SUPER', action = act.ActivateTab(6) },
		--   { key = '8', mods = 'SHIFT|CTRL', action = act.ActivateTab(7) },
		--   { key = '8', mods = 'SUPER', action = act.ActivateTab(7) },
		--   { key = '9', mods = 'SHIFT|CTRL', action = act.ActivateTab(-1) },
		--   { key = '9', mods = 'SUPER', action = act.ActivateTab(-1) },
		--   { key = '=', mods = 'CTRL', action = act.IncreaseFontSize },
		--   { key = '=', mods = 'SHIFT|CTRL', action = act.IncreaseFontSize },
		--   { key = '=', mods = 'SUPER', action = act.IncreaseFontSize },
		--   { key = '@', mods = 'CTRL', action = act.ActivateTab(1) },
		--   { key = '@', mods = 'SHIFT|CTRL', action = act.ActivateTab(1) },
		--   { key = 'C', mods = 'CTRL', action = act.CopyTo 'Clipboard' },
		--   { key = 'C', mods = 'SHIFT|CTRL', action = act.CopyTo 'Clipboard' },
		--   { key = 'F', mods = 'CTRL', action = act.Search 'CurrentSelectionOrEmptyString' },
		--   { key = 'F', mods = 'SHIFT|CTRL', action = act.Search 'CurrentSelectionOrEmptyString' },
		--   { key = 'K', mods = 'CTRL', action = act.ClearScrollback 'ScrollbackOnly' },
		--   { key = 'K', mods = 'SHIFT|CTRL', action = act.ClearScrollback 'ScrollbackOnly' },
		--   { key = 'L', mods = 'CTRL', action = act.ShowDebugOverlay },
		--   { key = 'L', mods = 'SHIFT|CTRL', action = act.ShowDebugOverlay },
		--   { key = 'M', mods = 'CTRL', action = act.Hide },
		--   { key = 'M', mods = 'SHIFT|CTRL', action = act.Hide },
		--   { key = 'N', mods = 'CTRL', action = act.SpawnWindow },
		--   { key = 'N', mods = 'SHIFT|CTRL', action = act.SpawnWindow },
		--   { key = 'P', mods = 'CTRL', action = act.ActivateCommandPalette },
		--   { key = 'P', mods = 'SHIFT|CTRL', action = act.ActivateCommandPalette },
		{ key = "R", mods = "CTRL", action = act.ReloadConfiguration },
		{ key = "R", mods = "SHIFT|CTRL", action = act.ReloadConfiguration },

		key_prefixed("=", "LEADER", actions.increase_opacity),
		key_prefixed("-", "LEADER", actions.decrease_opacity),
		--   { key = 'T', mods = 'CTRL', action = act.SpawnTab 'CurrentPaneDomain' },
		--   { key = 'T', mods = 'SHIFT|CTRL', action = act.SpawnTab 'CurrentPaneDomain' },
		--   { key = 'U', mods = 'CTRL', action = act.CharSelect{ copy_on_select = true, copy_to =  'ClipboardAndPrimarySelection' } },
		--   { key = 'U', mods = 'SHIFT|CTRL', action = act.CharSelect{ copy_on_select = true, copy_to =  'ClipboardAndPrimarySelection' } },
		--   { key = 'V', mods = 'CTRL', action = act.PasteFrom 'Clipboard' },
		--   { key = 'V', mods = 'SHIFT|CTRL', action = act.PasteFrom 'Clipboard' },
		--   { key = 'W', mods = 'CTRL', action = act.CloseCurrentTab{ confirm = true } },
		--   { key = 'W', mods = 'SHIFT|CTRL', action = act.CloseCurrentTab{ confirm = true } },
		--   { key = 'X', mods = 'CTRL', action = act.ActivateCopyMode },
		--   { key = 'X', mods = 'SHIFT|CTRL', action = act.ActivateCopyMode },
		--   { key = 'Z', mods = 'CTRL', action = act.TogglePaneZoomState },
		--   { key = 'Z', mods = 'SHIFT|CTRL', action = act.TogglePaneZoomState },
		--   { key = '[', mods = 'SHIFT|SUPER', action = act.ActivateTabRelative(-1) },
		--   { key = ']', mods = 'SHIFT|SUPER', action = act.ActivateTabRelative(1) },
		--   { key = '^', mods = 'CTRL', action = act.ActivateTab(5) },
		--   { key = '^', mods = 'SHIFT|CTRL', action = act.ActivateTab(5) },
		--   { key = '_', mods = 'CTRL', action = act.DecreaseFontSize },
		--   { key = '_', mods = 'SHIFT|CTRL', action = act.DecreaseFontSize },
		--   { key = 'c', mods = 'SHIFT|CTRL', action = act.CopyTo 'Clipboard' },
		--   { key = 'c', mods = 'SUPER', action = act.CopyTo 'Clipboard' },
		--   { key = 'f', mods = 'SHIFT|CTRL', action = act.Search 'CurrentSelectionOrEmptyString' },
		--   { key = 'f', mods = 'SUPER', action = act.Search 'CurrentSelectionOrEmptyString' },
		--   { key = 'k', mods = 'SHIFT|CTRL', action = act.ClearScrollback 'ScrollbackOnly' },
		--   { key = 'k', mods = 'SUPER', action = act.ClearScrollback 'ScrollbackOnly' },
		--   { key = 'l', mods = 'SHIFT|CTRL', action = act.ShowDebugOverlay },
		--   { key = 'm', mods = 'SHIFT|CTRL', action = act.Hide },
		--   { key = 'm', mods = 'SUPER', action = act.Hide },
		--   { key = 'n', mods = 'SHIFT|CTRL', action = act.SpawnWindow },
		--   { key = 'n', mods = 'SUPER', action = act.SpawnWindow },
		key_prefixed("n", "LEADER", act.SwitchWorkspaceRelative(-1)),
		key_prefixed("p", "LEADER", act.SwitchWorkspaceRelative(1)),
		--   { key = 'p', mods = 'SHIFT|CTRL', action = act.ActivateCommandPalette },
		--   { key = 'r', mods = 'SHIFT|CTRL', action = act.ReloadConfiguration },
		--   { key = 'r', mods = 'SUPER', action = act.ReloadConfiguration },
		--   { key = 't', mods = 'SHIFT|CTRL', action = act.SpawnTab 'CurrentPaneDomain' },
		--   { key = 't', mods = 'SUPER', action = act.SpawnTab 'CurrentPaneDomain' },
		--   { key = 'u', mods = 'SHIFT|CTRL', action = act.CharSelect{ copy_on_select = true, copy_to =  'ClipboardAndPrimarySelection' } },
		{ key = "v", mods = "SHIFT|CTRL", action = act.PasteFrom("Clipboard") },
		{ key = "v", mods = "SUPER", action = act.PasteFrom("Clipboard") },
		--   { key = 'w', mods = 'SHIFT|CTRL', action = act.CloseCurrentTab{ confirm = true } },
		--   { key = 'w', mods = 'SUPER', action = act.CloseCurrentTab{ confirm = true } },
		--   { key = 'x', mods = 'SHIFT|CTRL', action = act.ActivateCopyMode },
		--   { key = 'z', mods = 'SHIFT|CTRL', action = act.TogglePaneZoomState },
		--   { key = '{', mods = 'SUPER', action = act.ActivateTabRelative(-1) },
		--   { key = '{', mods = 'SHIFT|SUPER', action = act.ActivateTabRelative(-1) },
		--   { key = '}', mods = 'SUPER', action = act.ActivateTabRelative(1) },
		--   { key = '}', mods = 'SHIFT|SUPER', action = act.ActivateTabRelative(1) },
		--   { key = 'phys:Space', mods = 'SHIFT|CTRL', action = act.QuickSelect },
		--   { key = 'PageUp', mods = 'SHIFT', action = act.ScrollByPage(-1) },
		--   { key = 'PageUp', mods = 'CTRL', action = act.ActivateTabRelative(-1) },
		--   { key = 'PageUp', mods = 'SHIFT|CTRL', action = act.MoveTabRelative(-1) },
		--   { key = 'PageDown', mods = 'SHIFT', action = act.ScrollByPage(1) },
		--   { key = 'PageDown', mods = 'CTRL', action = act.ActivateTabRelative(1) },
		--   { key = 'PageDown', mods = 'SHIFT|CTRL', action = act.MoveTabRelative(1) },
		--   { key = 'LeftArrow', mods = 'SHIFT|CTRL', action = act.ActivatePaneDirection 'Left' },
		--   { key = 'LeftArrow', mods = 'SHIFT|ALT|CTRL', action = act.AdjustPaneSize{ 'Left', 1 } },
		--   { key = 'RightArrow', mods = 'SHIFT|CTRL', action = act.ActivatePaneDirection 'Right' },
		--   { key = 'RightArrow', mods = 'SHIFT|ALT|CTRL', action = act.AdjustPaneSize{ 'Right', 1 } },
		--   { key = 'UpArrow', mods = 'SHIFT|CTRL', action = act.ActivatePaneDirection 'Up' },
		--   { key = 'UpArrow', mods = 'SHIFT|ALT|CTRL', action = act.AdjustPaneSize{ 'Up', 1 } },
		--   { key = 'DownArrow', mods = 'SHIFT|CTRL', action = act.ActivatePaneDirection 'Down' },
		--   { key = 'DownArrow', mods = 'SHIFT|ALT|CTRL', action = act.AdjustPaneSize{ 'Down', 1 } },
		--   { key = 'Insert', mods = 'SHIFT', action = act.PasteFrom 'PrimarySelection' },
		--   { key = 'Insert', mods = 'CTRL', action = act.CopyTo 'PrimarySelection' },
		--   { key = 'Copy', mods = 'NONE', action = act.CopyTo 'Clipboard' },
		--   { key = 'Paste', mods = 'NONE', action = act.PasteFrom 'Clipboard' },
	}
	config.key_tables = {
		copy_mode = {
			{ key = "Tab", mods = "NONE", action = act.CopyMode("MoveForwardWord") },
			{ key = "Tab", mods = "SHIFT", action = act.CopyMode("MoveBackwardWord") },
			{ key = "Enter", mods = "NONE", action = act.CopyMode("MoveToStartOfNextLine") },
			{ key = "Escape", mods = "NONE", action = act.CopyMode("Close") },
			{ key = "Space", mods = "NONE", action = act.CopyMode({ SetSelectionMode = "Cell" }) },
			{ key = "$", mods = "NONE", action = act.CopyMode("MoveToEndOfLineContent") },
			{ key = "$", mods = "SHIFT", action = act.CopyMode("MoveToEndOfLineContent") },
			{ key = ",", mods = "NONE", action = act.CopyMode("JumpReverse") },
			{ key = "0", mods = "NONE", action = act.CopyMode("MoveToStartOfLine") },
			{ key = ";", mods = "NONE", action = act.CopyMode("JumpAgain") },
			{ key = "F", mods = "NONE", action = act.CopyMode({ JumpBackward = { prev_char = false } }) },
			{ key = "F", mods = "SHIFT", action = act.CopyMode({ JumpBackward = { prev_char = false } }) },
			{ key = "G", mods = "NONE", action = act.CopyMode("MoveToScrollbackBottom") },
			{ key = "G", mods = "SHIFT", action = act.CopyMode("MoveToScrollbackBottom") },
			{ key = "H", mods = "NONE", action = act.CopyMode("MoveToViewportTop") },
			{ key = "H", mods = "SHIFT", action = act.CopyMode("MoveToViewportTop") },
			{ key = "L", mods = "NONE", action = act.CopyMode("MoveToViewportBottom") },
			{ key = "L", mods = "SHIFT", action = act.CopyMode("MoveToViewportBottom") },
			{ key = "M", mods = "NONE", action = act.CopyMode("MoveToViewportMiddle") },
			{ key = "M", mods = "SHIFT", action = act.CopyMode("MoveToViewportMiddle") },
			{ key = "O", mods = "NONE", action = act.CopyMode("MoveToSelectionOtherEndHoriz") },
			{ key = "O", mods = "SHIFT", action = act.CopyMode("MoveToSelectionOtherEndHoriz") },
			{ key = "T", mods = "NONE", action = act.CopyMode({ JumpBackward = { prev_char = true } }) },
			{ key = "T", mods = "SHIFT", action = act.CopyMode({ JumpBackward = { prev_char = true } }) },
			{ key = "V", mods = "NONE", action = act.CopyMode({ SetSelectionMode = "Line" }) },
			{ key = "V", mods = "SHIFT", action = act.CopyMode({ SetSelectionMode = "Line" }) },
			{ key = "^", mods = "NONE", action = act.CopyMode("MoveToStartOfLineContent") },
			{ key = "^", mods = "SHIFT", action = act.CopyMode("MoveToStartOfLineContent") },
			{ key = "b", mods = "NONE", action = act.CopyMode("MoveBackwardWord") },
			{ key = "b", mods = "ALT", action = act.CopyMode("MoveBackwardWord") },
			{ key = "b", mods = "CTRL", action = act.CopyMode("PageUp") },
			{ key = "c", mods = "CTRL", action = act.CopyMode("Close") },
			{ key = "d", mods = "CTRL", action = act.CopyMode({ MoveByPage = 0.5 }) },
			{ key = "e", mods = "NONE", action = act.CopyMode("MoveForwardWordEnd") },
			{ key = "f", mods = "NONE", action = act.CopyMode({ JumpForward = { prev_char = false } }) },
			{ key = "f", mods = "ALT", action = act.CopyMode("MoveForwardWord") },
			{ key = "f", mods = "CTRL", action = act.CopyMode("PageDown") },
			{ key = "g", mods = "NONE", action = act.CopyMode("MoveToScrollbackTop") },
			{ key = "g", mods = "CTRL", action = act.CopyMode("Close") },
			{ key = "h", mods = "NONE", action = act.CopyMode("MoveLeft") },
			{ key = "j", mods = "NONE", action = act.CopyMode("MoveDown") },
			{ key = "k", mods = "NONE", action = act.CopyMode("MoveUp") },
			{ key = "l", mods = "NONE", action = act.CopyMode("MoveRight") },
			{ key = "m", mods = "ALT", action = act.CopyMode("MoveToStartOfLineContent") },
			{ key = "o", mods = "NONE", action = act.CopyMode("MoveToSelectionOtherEnd") },
			{ key = "q", mods = "NONE", action = act.CopyMode("Close") },
			{ key = "t", mods = "NONE", action = act.CopyMode({ JumpForward = { prev_char = true } }) },
			{ key = "u", mods = "CTRL", action = act.CopyMode({ MoveByPage = -0.5 }) },
			{ key = "v", mods = "NONE", action = act.CopyMode({ SetSelectionMode = "Cell" }) },
			{ key = "v", mods = "CTRL", action = act.CopyMode({ SetSelectionMode = "Block" }) },
			{ key = "w", mods = "NONE", action = act.CopyMode("MoveForwardWord") },
			{
				key = "y",
				mods = "NONE",
				action = act.Multiple({ { CopyTo = "ClipboardAndPrimarySelection" }, { CopyMode = "Close" } }),
			},
			{ key = "PageUp", mods = "NONE", action = act.CopyMode("PageUp") },
			{ key = "PageDown", mods = "NONE", action = act.CopyMode("PageDown") },
			{ key = "End", mods = "NONE", action = act.CopyMode("MoveToEndOfLineContent") },
			{ key = "Home", mods = "NONE", action = act.CopyMode("MoveToStartOfLine") },
			{ key = "LeftArrow", mods = "NONE", action = act.CopyMode("MoveLeft") },
			{ key = "LeftArrow", mods = "ALT", action = act.CopyMode("MoveBackwardWord") },
			{ key = "RightArrow", mods = "NONE", action = act.CopyMode("MoveRight") },
			{ key = "RightArrow", mods = "ALT", action = act.CopyMode("MoveForwardWord") },
			{ key = "UpArrow", mods = "NONE", action = act.CopyMode("MoveUp") },
			{ key = "DownArrow", mods = "NONE", action = act.CopyMode("MoveDown") },
		},
		search_mode = {
			{ key = "Enter", mods = "NONE", action = act.CopyMode("PriorMatch") },
			{ key = "Escape", mods = "NONE", action = act.CopyMode("Close") },
			{ key = "n", mods = "CTRL", action = act.CopyMode("NextMatch") },
			{ key = "p", mods = "CTRL", action = act.CopyMode("PriorMatch") },
			{ key = "r", mods = "CTRL", action = act.CopyMode("CycleMatchType") },
			{ key = "u", mods = "CTRL", action = act.CopyMode("ClearPattern") },
			{ key = "PageUp", mods = "NONE", action = act.CopyMode("PriorMatchPage") },
			{ key = "PageDown", mods = "NONE", action = act.CopyMode("NextMatchPage") },
			{ key = "UpArrow", mods = "NONE", action = act.CopyMode("PriorMatch") },
			{ key = "DownArrow", mods = "NONE", action = act.CopyMode("NextMatch") },
		},
	}
end

return {
	apply = apply,
}
