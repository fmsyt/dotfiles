function herdr --wrap herdr
    __wezterm_set_user_var TMUX_IN_HERDR 1

    function _clear --on-event fish_postexec
        __wezterm_set_user_var TMUX_IN_HERDR 0
    end

    command herdr $argv
end
