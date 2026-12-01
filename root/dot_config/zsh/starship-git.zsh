# Keep Starship's Git status and line counts off the prompt's critical path.
typeset -gi _starship_git_fd=${_starship_git_fd:--1}
typeset -gi _starship_git_refresh=1 _starship_git_last_start=0
typeset -g _starship_git_dir= _starship_git_job_dir
unset STARSHIP_GIT_DETAILS

_starship_git_preexec() {
    _starship_git_refresh=1
}

_starship_git_precmd() {
    if [[ $_starship_git_dir != $PWD ]]; then
        _starship_git_dir=$PWD
        _starship_git_refresh=1
        unset STARSHIP_GIT_DETAILS
    fi

    # One job at a time. Empty Enter can refresh external edits, but must not
    # cancel in-flight scans or start a new one on every redraw.
    (( _starship_git_fd == -1 )) || return 0
    (( _starship_git_refresh || SECONDS - _starship_git_last_start >= 2 )) || return 0
    _starship_git_refresh=0
    _starship_git_last_start=$SECONDS
    _starship_git_job_dir=$PWD
    exec {_starship_git_fd}< <(
        # Pass plain ANSI; the main Starship render wraps it for ZLE and fill.
        local details
        details=$(STARSHIP_SHELL='' GIT_OPTIONAL_LOCKS=0 command starship prompt --profile git_details 2>/dev/null)
        print -r -- "${details#$'\n'}"
    )
    zle -F $_starship_git_fd _starship_git_ready
}

_starship_git_ready() {
    local fd=$1 details
    IFS= read -r -u "$fd" details
    zle -F "$fd"
    exec {fd}<&-
    _starship_git_fd=-1

    if [[ $_starship_git_job_dir == $PWD && $details != ${STARSHIP_GIT_DETAILS-} ]]; then
        export STARSHIP_GIT_DETAILS=$details
        zle .reset-prompt
    fi
    # A command or cd may have occurred while the previous job was running.
    (( !_starship_git_refresh )) || _starship_git_precmd
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec _starship_git_preexec
add-zsh-hook precmd _starship_git_precmd
