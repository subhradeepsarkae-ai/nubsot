#!/usr/bin/env bash

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nubsot"
BINDINGS_FILE="$CONFIG_DIR/bindings.conf"
HYPRLAND_CONF="$CONFIG_DIR/hyprland.conf"
SCREENSHOT_DIR="${HOME}/Pictures/Screenshots"
HELPER="$CONFIG_DIR/helper.sh"

R='\033[0;31m'; G='\033[0;32m'; Y='\033[0;33m'; B='\033[0;34m'; NC='\033[0m'

usage() {
	cat <<EOF
${B}ns${NC} — universal screenshot tool

${B}Usage:${NC}
  ns <key> --select        Bind key for region capture
  ns <key> --full          Bind key for fullscreen capture
  ns list                  List active bindings
  ns remove <key>          Remove a binding
  ns --select              Take a region screenshot now
  ns --full                Take a fullscreen screenshot now

${B}Examples:${NC}
  ns ctrl+i --select       Ctrl+I → region select
  ns ctrl+o --full         Ctrl+O → fullscreen
  ns super+shift+s --select

${B}Key format:${NC}  ctrl, alt, super, shift separated by +
EOF
	exit 0
}

mkdir -p "$CONFIG_DIR" "$SCREENSHOT_DIR"

# ── Environment detection ──

detect_env() {
	if command -v hyprctl &>/dev/null && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
		if [[ -f ~/.config/hypr/hyprland.lua ]]; then echo "hyprland-ml4w"
		else echo "hyprland"
		fi
	elif [[ -n "${SWAYSOCK:-}" ]]; then
		echo "sway"
	elif [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]]; then
		if command -v gnome-screenshot &>/dev/null; then echo "gnome"
		elif command -v spectacle &>/dev/null; then echo "kde"
		else echo "wayland"
		fi
	elif [[ -n "${DISPLAY:-}" ]]; then
		echo "x11"
	else
		echo "unknown"
	fi
}

# ── Clipboard tool detection ──

clip_cmd() {
	if command -v wl-copy &>/dev/null; then echo "wl-copy"
	elif command -v xclip &>/dev/null; then echo "xclip -selection clipboard -target image/png"
	fi
}

# ── Key combo parsing ──

parse_combo() {
	local combo=$1 IFS='+' parts
	read -ra parts <<<"$combo"
	COMB_KEY="${parts[-1]}"
	unset 'parts[${#parts[@]}-1]'
	COMB_MODS="${parts[*]}"
}

# ── Key format normalizers ──

norm_hypr() {
	local mods=$1 key=$2 result=""
	for m in $mods; do
		case ${m,,} in ctrl) result+="CTRL," ;; alt) result+="ALT," ;; super) result+="SUPER," ;; shift) result+="SHIFT," ;; esac
	done
	echo "${result%,},${key^^}"
}

norm_xbk() {
	local mods=$1 key=$2 result=""
	for m in $mods; do
		case ${m,,} in ctrl) result+="Control + " ;; alt) result+="Alt + " ;; super) result+="Mod4 + " ;; shift) result+="Shift + " ;; esac
	done
	echo "$result${key,,}"
}

norm_gnome() {
	local mods=$1 key=$2 result=""
	for m in $mods; do
		case ${m,,} in ctrl) result+="<Control>" ;; alt) result+="<Alt>" ;; super) result+="<Super>" ;; shift) result+="<Shift>" ;; esac
	done
	echo "$result${key,,}"
}

norm_kde() {
	local mods=$1 key=$2 result=""
	for m in $mods; do
		case ${m,,} in ctrl) result+="Ctrl+" ;; alt) result+="Alt+" ;; super) result+="Meta+" ;; shift) result+="Shift+" ;; esac
	done
	echo "$result${key,,}"
}

# ── Immediate screenshot (run now) ──

take_screenshot() {
	local mode=$1
	local env
	env=$(detect_env)
	local timestamp
	timestamp=$(date +%Y-%m-%d_%H%M%S)
	local file="$SCREENSHOT_DIR/ns_${timestamp}.png"
	local clip
	clip=$(clip_cmd)

	echo -e "${B}ℹ${NC} Capturing ${mode} screenshot..."

	case $env in
	hyprland|sway|wayland)
		if [[ $mode == select ]]; then grim -g "$(slurp)" "$file"
		else grim "$file"
		fi ;;
	x11)
		if command -v maim &>/dev/null; then
			[[ $mode == select ]] && maim -s "$file" || maim "$file"
		elif command -v import &>/dev/null; then
			[[ $mode == select ]] && import "$file" || import -window root "$file"
		else
			echo -e "${R}✗${NC} Install maim or imagemagick"; return 1
		fi ;;
	gnome)
		[[ $mode == select ]] && gnome-screenshot -af "$file" || gnome-screenshot -f "$file" ;;
	kde)
		[[ $mode == select ]] && spectacle -r -b -o "$file" || spectacle -f -b -o "$file" ;;
	*)
		if command -v grim &>/dev/null && command -v slurp &>/dev/null; then
			[[ $mode == select ]] && grim -g "$(slurp)" "$file" || grim "$file"
		elif command -v flameshot &>/dev/null; then
			[[ $mode == select ]] && flameshot gui -p "$SCREENSHOT_DIR" || flameshot full -p "$SCREENSHOT_DIR"
		else
			echo -e "${R}✗${NC} No screenshot tool found"; return 1
		fi ;;
	esac

	if [[ -f $file ]]; then
		[[ -n $clip ]] && eval "$clip" < "$file" 2>/dev/null || true
		command -v notify-send &>/dev/null && notify-send "ns" "Screenshot saved" 2>/dev/null || true
		echo -e "${G}✓${NC} Saved: $file"
	else
		echo -e "${G}✓${NC} Screenshot captured"
	fi
}

# ── Generate helper script for keybindings ──

generate_helper() {
	local env
	env=$(detect_env)

	cat > "$HELPER" <<'HELPER_EOF'
#!/usr/bin/env bash
SCREENSHOT_DIR="$HOME/Pictures/Screenshots"
mkdir -p "$SCREENSHOT_DIR"
HELPER_EOF

	chmod +x "$HELPER"

	cat >> "$HELPER" <<HELPER_EOF

mode="\$1"
timestamp=\$(date +%Y-%m-%d_%H%M%S)
file="\$SCREENSHOT_DIR/ns_\${timestamp}.png"

HELPER_EOF

	case $env in
	hyprland|sway|wayland)
		cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	grim -g "$(slurp)" "$file"
else
	grim "$file"
fi
HELPER_EOF
		;;
	x11)
		if command -v maim &>/dev/null; then
			cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	maim -s "$file"
else
	maim "$file"
fi
HELPER_EOF
		else
			cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	import "$file"
else
	import -window root "$file"
fi
HELPER_EOF
		fi
		;;
	gnome)
		cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	gnome-screenshot -af "$file"
else
	gnome-screenshot -f "$file"
fi
HELPER_EOF
		;;
	kde)
		cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	spectacle -r -b -o "$file"
else
	spectacle -f -b -o "$file"
fi
HELPER_EOF
		;;
	*)
		cat >> "$HELPER" <<'HELPER_EOF'
if [[ $mode == select ]]; then
	grim -g "$(slurp)" "$file"
else
	grim "$file"
fi
HELPER_EOF
		;;
	esac

	cat >> "$HELPER" <<'HELPER_EOF'

if [[ -f $file ]]; then
	if command -v wl-copy &>/dev/null; then
		wl-copy < "$file" 2>/dev/null
	elif command -v xclip &>/dev/null; then
		xclip -selection clipboard -target image/png < "$file" 2>/dev/null
	fi
	command -v notify-send &>/dev/null && notify-send "ns" "Screenshot saved" 2>/dev/null
fi
HELPER_EOF
}

# ── Regenerate Hyprland config from bindings ──

regenerate_hypr_conf() {
	: > "$HYPRLAND_CONF"
	[[ ! -f $BINDINGS_FILE ]] && return
	local c m ml4w=false
	[[ -f ~/.config/hypr/hyprland.lua ]] && ml4w=true
	while IFS=' ' read -r c m; do
		[[ -z $c ]] && continue
		parse_combo "$c"
		local h
		h=$(norm_hypr "$COMB_MODS" "$COMB_KEY")
		local hmods="${h%,*}" hkey="${h#*,}"
		echo "bind = $hmods, $hkey, exec, $HELPER $m" >> "$HYPRLAND_CONF"
	done < "$BINDINGS_FILE"
	if $ml4w; then
		local custom_lua="$HOME/.config/hypr/custom.lua"
		: > "$custom_lua"
		echo "-- nubsot screenshot bindings" >> "$custom_lua"
		local mode_disp
		while IFS=' ' read -r c m; do
			[[ -z $c ]] && continue
			parse_combo "$c"
			local h
			h=$(norm_hypr "$COMB_MODS" "$COMB_KEY")
			local hmods="${h%,*}" hkey="${h#*,}"
			[[ $m == select ]] && mode_disp="region" || mode_disp="fullscreen"
			echo "hl.bind(\"$hmods + $hkey\", hl.dsp.exec_cmd(\"$HELPER $m\"), { description = \"ns screenshot $mode_disp\" })" >> "$custom_lua"
		done < "$BINDINGS_FILE"
	fi
	hyprctl reload >/dev/null 2>&1 || true
}

# ── Apply keybinding ──

apply_binding() {
	local combo=$1 mode=$2 env
	env=$(detect_env)
	parse_combo "$combo"

	generate_helper

	case $env in
		hyprland)
		local h
		h=$(norm_hypr "$COMB_MODS" "$COMB_KEY")
		local hmods="${h%,*}" hkey="${h#*,}"
		hyprctl --batch "keyword bind $hmods,$hkey,exec,$HELPER $mode" >/dev/null 2>&1 || hyprctl keyword bind "$hmods,$hkey,exec,$HELPER $mode" >/dev/null 2>&1 || echo -e "${Y}⚠${NC} hyprctl bind failed"
		echo -e "${G}✓${NC} Bound: $combo → $mode (Hyprland)"
		mkdir -p "$(dirname ~/.config/hypr/hyprland.conf)"
		touch ~/.config/hypr/hyprland.conf
		if ! grep -q "nubsot/hyprland.conf" ~/.config/hypr/hyprland.conf 2>/dev/null; then
			echo "source = $HYPRLAND_CONF" >> ~/.config/hypr/hyprland.conf
		fi
		;;
	hyprland-ml4w)
		local h
		h=$(norm_hypr "$COMB_MODS" "$COMB_KEY")
		local hmods="${h%,*}" hkey="${h#*,}"
		local mode_disp
		[[ $mode == select ]] && mode_disp="region" || mode_disp="fullscreen"
		local custom_lua="$HOME/.config/hypr/custom.lua"
		if ! grep -q "nubsot screenshot" "$custom_lua" 2>/dev/null; then
			echo "" >> "$custom_lua"
			echo "-- nubsot screenshot bindings" >> "$custom_lua"
		fi
		echo "hl.bind(\"$hmods + $hkey\", hl.dsp.exec_cmd(\"$HELPER $mode\"), { description = \"ns screenshot $mode_disp\" })" >> "$custom_lua"
		hyprctl reload >/dev/null 2>&1 || true
		echo -e "${G}✓${NC} Bound: $combo → $mode (Hyprland ML4W)"
		;;
	sway)
		local h
		h=$(norm_hypr "$COMB_MODS" "$COMB_KEY" | tr ',' '+')
		swaymsg "bindcode --to-code $h exec $HELPER $mode" 2>/dev/null || echo -e "${Y}⚠${NC} swaymsg failed"
		echo -e "${G}✓${NC} Bound: $combo → $mode (Sway)"
		;;
	x11)
		local x
		x=$(norm_xbk "$COMB_MODS" "$COMB_KEY")
		local xbk="$HOME/.xbindkeysrc"
		{
			echo "\"$HELPER $mode\""
			echo "  $x"
			echo ""
		} >> "$xbk"
		killall xbindkeys 2>/dev/null || true
		xbindkeys 2>/dev/null || echo -e "${Y}⚠${NC} Install xbindkeys for keybinding"
		echo -e "${G}✓${NC} Bound: $combo → $mode (xbindkeys)"
		;;
	gnome)
		local g
		g=$(norm_gnome "$COMB_MODS" "$COMB_KEY")
		local gname="ns-${mode}-$(echo "$combo" | tr '+ ' '--')"
		local gpath="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/${gname}/"
		gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:"$gpath" name "$combo $mode" 2>/dev/null || true
		gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:"$gpath" binding "$g" 2>/dev/null || true
		gsettings set org.gnome.settings-daemon.plugins.media-keys.custom-keybinding:"$gpath" command "$HELPER $mode" 2>/dev/null || true
		echo -e "${G}✓${NC} Bound: $combo → $mode (GNOME)"
		;;
	kde)
		local k
		k=$(norm_kde "$COMB_MODS" "$COMB_KEY")
		echo -e "${Y}⚠${NC} KDE: Add manually: System Settings → Shortcuts → Custom"
		echo "  Key: $k → Command: $HELPER $mode"
		;;
	*)
		echo -e "${Y}⚠${NC} Unsupported for keybinding. Bind this command to $combo:"
		echo "    $HELPER $mode"
		;;
	esac

	[[ -f $BINDINGS_FILE ]] && grep -v "^$combo " "$BINDINGS_FILE" > "$BINDINGS_FILE.tmp" 2>/dev/null; mv "$BINDINGS_FILE.tmp" "$BINDINGS_FILE" 2>/dev/null
	echo "$combo $mode" >> "$BINDINGS_FILE"

	regenerate_hypr_conf

	echo -e "${G}✓${NC} Saved binding"
}

# ── Remove binding ──

remove_binding() {
	local combo=$1
	if [[ ! -f $BINDINGS_FILE ]]; then
		echo -e "${R}✗${NC} No bindings found"; return 1
	fi
	if ! grep -q "^$combo " "$BINDINGS_FILE" 2>/dev/null; then
		echo -e "${R}✗${NC} Binding '$combo' not found"; return 1
	fi
	grep -v "^$combo " "$BINDINGS_FILE" > "$BINDINGS_FILE.tmp" 2>/dev/null; mv "$BINDINGS_FILE.tmp" "$BINDINGS_FILE" 2>/dev/null

	regenerate_hypr_conf

	echo -e "${G}✓${NC} Removed: $combo"
}

# ── List bindings ──

list_bindings() {
	if [[ ! -f $BINDINGS_FILE ]] || [[ ! -s $BINDINGS_FILE ]]; then
		echo "No bindings configured."
		echo "  ns <key> --select   or   ns <key> --full"
		return
	fi
	echo -e "${B}Active bindings:${NC}"
	while IFS=' ' read -r combo mode; do
		[[ -z $combo ]] && continue
		printf "  ${G}%s${NC} → %s\n" "$combo" "$mode"
	done < "$BINDINGS_FILE"
}

# ── Regenerate all saved bindings ──

regenerate_all() {
	[[ ! -f $BINDINGS_FILE ]] && return
	local combo mode
	while IFS=' ' read -r combo mode; do
		[[ -z $combo ]] && continue
		apply_binding "$combo" "$mode"
	done < "$BINDINGS_FILE"
}

# ─── MAIN ───

[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0  # allow sourcing

[[ $# -eq 0 ]] && usage

case $1 in
--help|-h) usage ;;
list) list_bindings ;;
remove) [[ -z ${2:-} ]] && usage; remove_binding "$2" ;;
restore) regenerate_all ;;
--select|--full) take_screenshot "${1#--}" ;;
*)
	[[ $# -lt 2 ]] && usage
	mode="${2#--}"
	[[ $mode != select && $mode != full ]] && echo -e "${R}✗${NC} Use --select or --full" && exit 1
	apply_binding "$1" "$mode"
	;;
esac
