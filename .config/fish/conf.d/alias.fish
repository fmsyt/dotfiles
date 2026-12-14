alias ip='ip -color'

set -l use_bat 0
set -l bat_version 0
set -l batcat_version 0

# 各桁を100倍して比較する
if command -v bat >/dev/null 2>&1
    and bat --version >/dev/null 2>&1 # bat 0.26.0
    set bat_version (bat --version | awk '{print $2}' | awk -F. '{printf("%d%03d%03d\n", $1, $2, $3)}')
    set use_bat 1
end

if command -v batcat >/dev/null 2>&1
    and batcat --version >/dev/null 2>&1 # bat 0.24.0
    set batcat_version (batcat --version | awk '{print $2}' | awk -F. '{printf("%d%03d%03d\n", $1, $2, $3)}')
    set use_bat 1
end

if test $use_bat -eq 1
    if test $bat_version -ge $batcat_version
        alias cat='bat --style=plain --paging=never'
    else
        alias cat='batcat --style=plain --paging=never'
    end
end

abbr g git
abbr gs 'git status'
abbr gst 'git status'
abbr ga 'git add'
abbr ga. 'git add .'
abbr --set-cursor=% gcm 'git commit -m "%"'
abbr gc 'git commit'
abbr gp 'git push'
abbr gco 'git checkout'

abbr --command git co checkout

abbr lg lazygit

abbr d docker
abbr de 'docker exec -it'

abbr dc 'docker compose'
abbr dce 'docker compose exec'
abbr dcu 'docker compose up -d'
abbr dcub 'docker compose up --build -d'

abbr --set-cursor ff 'find % -type f'
abbr ff. 'find . -type f'

abbr --set-cursor fd 'find % -type d'
abbr fd. 'find . -type d'
for x in (seq 5)
    abbr --set-cursor ff$x "find % -maxdepth $x -type f"
    abbr ff$x. "find . -maxdepth $x -type f"

    abbr --set-cursor fd$x "find % -maxdepth $x -type d"
    abbr fd$x. "find . -maxdepth $x -type d"
end

function expand_awk_fields
    set -l numbers (string replace --regex '^\.' '' -- $argv[1] | string split ',')

    set -l fields
    for number in $numbers
        set --append fields (string join '' '$' $number)
    end

    printf "awk '{print %s}'" (string join ', ' -- $fields)
end

abbr --add awk_fields \
    --regex '^\.[1-9][0-9]*(,[1-9][0-9]*)*$' \
    --function expand_awk_fields

abbr --set-cursor nr 'npm run (jq -r ".scripts | keys[]" package.json | fzf)'

alias fzf='fzf --preview "bat --color=always --style=numbers --line-range :500 {}"'

abbr t tmux
abbr tn 'tmux new -s'
abbr ta tmux-attach
