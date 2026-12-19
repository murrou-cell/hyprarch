#!/usr/bin/env bash
# Waybar module: show the charge limit; "toggle" flips 80 <-> 100.
B=/sys/class/power_supply/BAT0/charge_control_end_threshold
if [[ "${1:-}" == toggle ]]; then
	if [[ $(cat "$B") -lt 100 ]]; then n=100; else n=80; fi
	sudo -n /usr/local/bin/battery-limit set "$n"
	pkill -RTMIN+9 waybar
	exit 0
fi
v=$(cat "$B" 2>/dev/null) || exit 0
if (( v < 100 )); then
	printf '{"text":"cap","class":"limited","tooltip":"Charge capped at %s%% (click for max)"}\n' "$v"
else
	printf '{"text":"max","class":"full","tooltip":"No charge limit (click to cap at 80%%)"}\n'
fi
