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
	printf '{"text":"max %s%%","class":"limited","tooltip":"Charge limit %s%% (click for full charge)"}\n' "$v" "$v"
else
	printf '{"text":"max 100%%","class":"full","tooltip":"No charge limit (click to limit to 80%%)"}\n'
fi
