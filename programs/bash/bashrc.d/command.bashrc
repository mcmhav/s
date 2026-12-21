#!/usr/bin/env bash

HISTSIZE=10000
HISTFILESIZE=2000
export HISTFILE=~/.bash_eternal_ish_history
HISTCONTROL=ignoreboth

unset PROMPT_COMMAND

function timer_start() {
	timer=${timer:-$SECONDS}
}

function timer_stop() {
	timer_show=$((SECONDS - timer))

	if [ "$timer_show" -gt "900" ]; then
		notifyer "Done!!!"
	fi

	unset timer
}
trap 'timer_start' DEBUG

function error_log() {
	promt_message=""
	promt_message_spacer=""
	if [[ $1 != 0 && $1 != 130 ]]; then
		# http://www.tldp.org/LDP/abs/html/exitcodes.html
		# no error
		# Ctrl + C - exit
		promt_message="▼"
		promt_message_spacer="|"
	else
		printf ""
	fi
}

function auto_zellij() {
	# Opt-in per machine: with CSYS_AUTO_ZELLIJ set (and not "0"), attach to (or create/resurrect)
	# the "work" zellij session once per login shell, e.g. from ssh and the Coder web terminal.
	# Editor terminals (VS Code, Zed) and shells already inside zellij are left alone. Detaching
	# drops to a plain shell.
	[ -n "$CSYS_AUTO_ZELLIJ" ] && [ "$CSYS_AUTO_ZELLIJ" != "0" ] && [ -z "$ZELLIJ" ] &&
		[ -z "$CSYS_AUTO_ZELLIJ_DONE" ] || return 0
	export CSYS_AUTO_ZELLIJ_DONE=1
	case "$TERM_PROGRAM" in vscode | zed) return 0 ;; esac
	[ -z "$CODER_SSH_SESSION_TYPE" ] && [ "$TERM" != "dumb" ] && [ -t 0 ] && [ -t 1 ] || return 0
	command -v zellij >/dev/null 2>&1 || return 0
	zellij attach --create work options --default-layout work
}

function promt_commands() {
	local curr_exit="$?"

	auto_zellij

	if [ "$CSYS_OS" == "$GITPOD_OS" ] || [ "$CSYS_OS" == "$CODER_OS" ]; then
		if [ -f "$CSYS_BASHRC_D/.setup_done" ] && [ -z "$CSYS_DISABLE_AUTO_FISH" ] && command -v fish >/dev/null 2>&1; then
			fish
		fi
	fi

	timer_stop
	error_log $curr_exit
}

PROMPT_COMMAND=promt_commands

if [ -n "$SSH_CLIENT" ] || [ -n "$SSH_TTY" ]; then
	IS_SSH_SESSION="1"
else
	case $(ps -o comm= -p $PPID 2>/dev/null) in
	sshd | */sshd) IS_SSH_SESSION="1" ;;
	esac
fi

PS1=''
PS1=$PS1'\[\e[0;31m\]${promt_message}\[\e[m\]'
PS1=$PS1'${promt_message_spacer}'
PS1=$PS1'\[\e[1;35m\]${timer_show}\[\e[m\]'
PS1=$PS1'|'
PS1=$PS1'\[\e['
if [ -n "$IS_SSH_SESSION" ]; then
	PS1=$PS1'1;31m'
else
	PS1=$PS1'1;32m'
fi
PS1=$PS1'\]\W\[\e[m\]'
# ❮ ❯ ❰ ❱ ◼ ▶ ▴ ▲ ▼ ⬘ ⌔ ∴ ⭓ ⭔ း ಃ 〓 💩
PS1=$PS1'\[\e['
if [ -n "$IS_SSH_SESSION" ]; then
	PS1=$PS1'0;34m'
else
	PS1=$PS1'0;31m'
fi
PS1=$PS1'\]⭓\[\e[m\] '

export PS1=$PS1
export PROMPT=$PS1
export PS2='> '

# '\e[x;ym $PS1 \e[m' Where:
#  - \e[ : Start color scheme.
#  - x;y : Color pair to use (x;y)
#  - $PS1 : Your shell prompt variable.
#  - \e[m : Stop color scheme.
