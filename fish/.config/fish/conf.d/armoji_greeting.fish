# ── armojidots · responsive greeting ────────────────
# The fetch layout follows the terminal width, and re-renders when the
# window is resized — until the first command is run. This also fixes the
# spawn race: the tiler resizes a new window right after it opens, so the
# width at shell-start is often wrong; the resize fires WINCH and we redraw.

function __armoji_tier
    set -l cols (tput cols 2>/dev/null; or echo 80)
    if set -q SIDEBAR; or test "$cols" -lt 38
        echo mini
    else if test "$cols" -lt 90
        echo stacked
    else
        echo wide
    end
end

# The fetch as set up in Spotlight › Customize › Fetch (built by fetch.py).
# Pictures are for kitty, which plays animated ones by itself; other terminals
# get fetch.py's text version.
function __armoji_logo
    set -l d ~/.config/armoji-shell/fetch
    if not test -f $d/kind
        command fastfetch $argv
        return
    end
    read -l kind rows lines <$d/kind
    if test "$kind" != image
        command fastfetch -c $d/config.jsonc $argv
    else if not test "$TERM" = xterm-kitty; or not type -q kitten
        command fastfetch -c $d/fallback.jsonc $argv
    else if contains -- top $argv
        # fastfetch can't put a kitty-icat logo on top
        kitten icat --align left $d/logo.png
        command fastfetch -c $d/config.jsonc --logo none
    else
        command fastfetch -c $d/config.jsonc
        # the picture may be taller than the info: continue below it
        for i in (seq (math "max(0, $rows - $lines)"))
            echo
        end
    end
end

# typed by hand it looks the same; with arguments it's plain fastfetch
function fastfetch
    if count $argv >/dev/null
        command fastfetch $argv
    else
        __armoji_logo
    end
end

function __armoji_fetch
    switch (__armoji_tier)
        case mini
            # sidebars / tiny windows: no greeting (the sidebar's colors only
            # refresh on a shell restart, so a colored line went stale)
        case stacked
            # cramped: logo on top, specs below so they don't collide
            __armoji_logo --logo-position top
        case '*'
            __armoji_logo
    end
end

# Redraw the greeting at the new size on resize, but only while the prompt
# is still fresh (no command run) and empty, and only if the tier changed.
function __armoji_greeting_winch --on-signal WINCH
    test "$__armoji_greeting_fresh" = 1; or return
    test -z (commandline); or return
    set -l t (__armoji_tier)
    test "$t" = "$__armoji_greeting_tier"; and return
    set -g __armoji_greeting_tier $t
    printf '\033[2J\033[H'
    __armoji_fetch
    # a repaint first moves up over the prompt's extra lines: make room
    for i in (fish_prompt)[2..]
        echo
    end
    commandline -f repaint
end

# Stop redrawing once the user actually runs something.
function __armoji_greeting_done --on-event fish_preexec
    set -g __armoji_greeting_fresh 0
end
