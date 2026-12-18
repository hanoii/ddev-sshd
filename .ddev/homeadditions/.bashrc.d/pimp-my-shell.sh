#ddev-generated

# umask
# Since Docker 29.6, `docker exec` processes (ddev exec/ssh, exec hooks) inherit
# umask 0000 from dockerd when it starts containerd (OrbStack, dind, rootless),
# so every file they create is world-writable.
# https://github.com/moby/moby/issues/53985
# Restore the usual 0022, but only when it is 0000 so a deliberate umask is kept.
[ "$(umask)" = 0000 ] && umask 022

# Path
export PATH=~/.bun/bin:~/.local/bin:~/.composer/vendor/bin:$PATH:/usr/games

# This is so that child processes have appropriate access to this var
export SHELL

# lazygit mac keybindings if host is mac
if [[ $DDEV_GOOS == 'darwin' ]] && ! grep -q '^[[:space:]]*moveWordLeft: <alt+left>$' ~/.config/lazygit/config.yml; then
  cat <<'YAML' >> ~/.config/lazygit/config.yml

keybinding:
  universal:
    moveWordLeft: <alt+left>
    moveWordRight: <alt+right>
    backspaceWord: <alt+backspace>
    forwardDeleteWord: <alt+delete>
    confirmInEditor: [<meta+enter>, <ctrl+s>]
YAML
fi

# ahoy
COMP_WORDBREAKS=${COMP_WORDBREAKS//:}

# z.lua
mkdir -p /mnt/ddev-project-cache/z.lua
_ZL_DATA=/mnt/ddev-project-cache/z.lua/.zlua
export _ZL_DATA

# go
# Everything go downloads or builds lives in the project cache so it survives
# restarts: GOPATH holds the module cache (pkg/mod, also where GOTOOLCHAIN
# downloads go) and `go install` binaries (bin), GOCACHE the build cache.
# Values already set (e.g. a project's web_environment) are kept.
export GOPATH=${GOPATH:-/mnt/ddev-project-cache/go}
export GOCACHE=${GOCACHE:-${GOPATH}/cache}
mkdir -p "${GOCACHE}"
export PATH=$PATH:/usr/local/go/bin:${GOPATH}/bin
unset GOARCH
unset GOOS

# rust
. ~/.cargo/env

# If not running interactively, don't do anything
case $- in
    *i*) ;;
      *) export DDEV_PIMP_MY_SHELL_NON_INTERACTIVE=true; return;;
esac

unset DDEV_PIMP_MY_SHELL_NON_INTERACTIVE
export DDEV_PIMP_MY_SHELL_INTERACTIVE=true

# fzf
eval "$(fzf --bash)"

# fzf-git
source /opt/fzf-git.sh/fzf-git.sh

# z.lua
if [[ "$BASHOPTS" =~ login_shell ]]; then
  eval "$(lua /opt/z.lua/z.lua --init bash enhanced once fzf)"
fi

# starship prompt
function set_win_title(){
  # Shortening $PWD
  # /var/www/html -> /v/w/html
  local short_pwd=$(echo "$PWD" | sed 's/\([^\/]\)[^\/]*\//\1\//g')
  echo -ne "\033]0;$@$PIMP_MY_SHELL_TITLE_PREFIX$DDEV_PROJECT/ddev: $short_pwd\007"
}
# The DEBUG trap runs before every simple command, including the rest of the
# shell's startup files and PROMPT_COMMAND, so the title only shows the first
# command typed at a prompt: drawing the prompt arms it, that command disarms it.
# Prompt hooks (starship, z.lua) and fzf key bindings leave it armed.
__pms_title_armed=
function __pms_title_preexec(){
  [[ -n $__pms_title_armed ]] || return
  case $BASH_COMMAND in
    starship_precmd*|_zlua_precmd*|__fzf_*) return ;;
  esac
  __pms_title_armed=
  set_win_title "${BASH_COMMAND} - "
}
function __pms_title_precmd(){
  set_win_title
  __pms_title_armed=1
}
starship_precmd_user_func="__pms_title_precmd"
trap __pms_title_preexec DEBUG
eval "$(starship init bash)"

# eza aliases to ls
# https://gist.github.com/AppleBoiy/04a249b6f64fd0fe1744aff759a0563b
alias ls='eza --color=always --group-directories-first --icons'
alias ll='eza -la --icons --octal-permissions --group-directories-first'
