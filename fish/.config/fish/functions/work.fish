function work --description "Claude workspace on debianlab: 'work' = home shell, 'work <project>' = tmux session in ~/projects/<project>"
    if set -q argv[1]
        mosh debianlab-claude -- tmux new -A -s $argv[1] -c /home/claude/projects/$argv[1]
    else
        mosh debianlab-claude -- tmux new -A -s main
    end
end
