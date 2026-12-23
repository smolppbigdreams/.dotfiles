set fish_greeting

if status is-login; and status is-interactive; and test -z "$DISPLAY"; and test (tty) = "/dev/tty1"
    exec start-umbriel
end

if systemctl --user is-active --quiet 2>/dev/null
    for line in (systemctl --user show-environment 2>/dev/null)
        set -l parts (string split -m 1 '=' -- $line)
        if test (count $parts) -eq 2
            if not contains -- $parts[1] PATH PWD SHLVL _
                set -gx $parts[1] $parts[2]
            end
        end
    end
end

fish_add_path $HOME/.local/bin $HOME/.local/share/cargo/bin

mise activate fish | source

if status is-interactive
    pay-respects fish --alias | source
    starship init fish | source
    zoxide init fish | source

    alias fzf 'fzf --preview "bat --color=always --style=numbers --line-range=:500 {}"'
    alias ls 'eza --tree --icons=auto --group-directories-first'
    alias ..='cd ..'
    alias ...='cd ../..'
    alias ....='cd ../../..'
    alias .....='cd ../../../..'
    alias ......='cd ../../../../..'
    alias cleanup='sudo pacman -Rns (pacman -Qtdq)'
    alias jctl="journalctl -p 3 -xb"

    abbr -a --position anywhere -- --help '--help | bat -plhelp'
    abbr -a --position anywhere -- -h '-h | bat -plhelp'
end
