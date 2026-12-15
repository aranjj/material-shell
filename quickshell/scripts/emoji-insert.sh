#!/usr/bin/env bash
# The picker starts this helper only once its keyboard layer has closed.
set -eu
emoji=${1:-}
target=${2:-}
[[ -n $emoji ]] || exit 0
copy() { wl-copy -- "$emoji"; }
if [[ ! $target =~ ^0x[0-9a-fA-F]+$ ]]; then
    copy
    exit 0
fi
for _ in {1..12}; do
    window=$(hyprctl activewindow -j 2>/dev/null || echo '{}')
    address=$(jq -r '.address // empty' <<<"$window")
    [[ -n $address ]] && break
    sleep 0.025
done
if [[ $address != "$target" ]]; then
    copy
    exit 0
fi
app=$(jq -r '.class // "" | ascii_downcase' <<<"$window")
case "$app" in
    *kitty*|*alacritty*|*foot*|*wezterm*|*ghostty*|*konsole*|*terminal*|*xterm*|*urxvt*|st|st-256color)
        keys=(-M ctrl -M shift -k v -m shift -m ctrl) ;;
    *chrome*|*chromium*|*electron*|*chatgpt*|*code*|*discord*|*brave*|*vivaldi*) keys=(-M ctrl -k v -m ctrl) ;;
    *) wtype -- "$emoji" && exit 0; keys=(-M ctrl -k v -m ctrl) ;;
esac
copy
sleep 0.05
[[ $(hyprctl activewindow -j | jq -r '.address // empty') == "$target" ]] || exit 0
wtype "${keys[@]}"
