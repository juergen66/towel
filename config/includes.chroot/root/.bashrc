# If not running interactively, don't do anything
[ -z "${PS1-}" ] && return

PATH="/root/bin/:${PATH}"
export PATH
. /usr/share/bash-completion/bash_completion

