function fish_prompt
    set -l last_status $status
    set_color blue
    echo -n (prompt_pwd --dir-length=1 --full-length-dirs=2)
    if test $last_status -eq 0
        set_color cyan
    else
        set_color red
    end
    echo -n '  ❯ '
    set_color normal
end
