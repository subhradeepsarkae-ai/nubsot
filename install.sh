#!/usr/bin/env bash
set -euo pipefail

R='\033[0;31m'; G='\033[0;32m'; Y='\033[0;33m'; B='\033[0;34m'; NC='\033[0m'

REPO="https://raw.githubusercontent.com/anomalyco/nubsot/main"
BIN_DIR="${HOME}/.local/bin"
BIN="${BIN_DIR}/ns"

echo -e "${B}ns${NC} — universal screenshot tool installer"
echo ""

# ── Download ns ──
mkdir -p "$BIN_DIR"
echo -e "${B}ℹ${NC} Downloading ns..."
if command -v curl &>/dev/null; then
	curl -fsSL "${REPO}/ns.sh" -o "$BIN" || {
		echo -e "${R}✗${NC} Download failed"; exit 1
	}
elif command -v wget &>/dev/null; then
	wget -q "${REPO}/ns.sh" -O "$BIN" || {
		echo -e "${R}✗${NC} Download failed"; exit 1
	}
else
	echo -e "${R}✗${NC} curl or wget required"; exit 1
fi
chmod +x "$BIN"
echo -e "${G}✓${NC} Installed to $BIN"

# ── Add to PATH ──
add_path() {
	local rc="$1"
	if [[ -f "$rc" ]]; then
		grep -q "\.local/bin" "$rc" 2>/dev/null && return
		echo "" >> "$rc"
		echo "# nubsot" >> "$rc"
		echo 'export PATH="${HOME}/.local/bin:${PATH}"' >> "$rc"
		echo -e "${G}✓${NC} Added ~/.local/bin to PATH in $rc"
	fi
}
add_path "${HOME}/.bashrc"
add_path "${HOME}/.zshrc"

# ── Detect environment & dependencies ──
detect_env() {
	if command -v hyprctl &>/dev/null && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then echo "hyprland"
	elif [[ -n "${SWAYSOCK:-}" ]]; then echo "sway"
	elif command -v gnome-screenshot &>/dev/null; then echo "gnome"
	elif command -v spectacle &>/dev/null; then echo "kde"
	elif [[ -n "${DISPLAY:-}" ]]; then echo "x11"
	elif [[ "${XDG_SESSION_TYPE:-}" == "wayland" ]]; then echo "wayland"
	else echo "unknown"
	fi
}

check_tools() {
	local missing=()
	for tool in "$@"; do
		command -v "$tool" &>/dev/null || missing+=("$tool")
	done
	echo "${missing[@]}"
}

install_missing() {
	local pkgs=("$@")
	[[ ${#pkgs[@]} -eq 0 ]] && return
	echo -e "${B}ℹ${NC} Installing: ${pkgs[*]}"

	local pm=""
	for cmd in pacman apt dnf zypper emerge xbps-install; do
		command -v "$cmd" &>/dev/null && pm="$cmd" && break
	done

	case $pm in
	pacman)
		sudo pacman -S --noconfirm "${pkgs[@]}" || true
		;;
	apt)
		sudo apt update -qq && sudo apt install -y "${pkgs[@]}" || true
		;;
	dnf)
		sudo dnf install -y "${pkgs[@]}" || true
		;;
	zypper)
		sudo zypper install -y "${pkgs[@]}" || true
		;;
	emerge)
		sudo emerge "${pkgs[@]}" || true
		;;
	xbps-install)
		sudo xbps-install -y "${pkgs[@]}" || true
		;;
	*)
		echo -e "${Y}⚠${NC} No package manager found. Install manually: ${pkgs[*]}"
		;;
	esac
}

ENV=$(detect_env)
echo -e "${B}ℹ${NC} Detected environment: ${ENV}"

case $ENV in
hyprland|sway|wayland)
	missing=$(check_tools grim slurp wl-clipboard notify-send)
	install_missing $missing
	;;
x11)
	missing=$(check_tools maim xclip xbindkeys import notify-send)
	if echo "$missing" | grep -q "maim\|import"; then
		install_missing maim
	fi
	install_missing $missing
	;;
gnome)
	# gnome-screenshot is usually pre-installed
	missing=$(check_tools notify-send)
	install_missing $missing
	;;
kde)
	missing=$(check_tools spectacle notify-send)
	install_missing $missing
	;;
*)
	echo -e "${Y}⚠${NC} Unknown environment. Installing generic tools..."
	missing=$(check_tools grim slurp wl-clipboard maim xclip notify-send)
	install_missing $missing
	;;
esac

echo ""
echo -e "${G}✓${NC} Installation complete!"
echo ""
echo "  ${B}Usage:${NC}"
echo "    ns ctrl+i --select     Bind Ctrl+I → region capture"
echo "    ns ctrl+o --full       Bind Ctrl+O → fullscreen"
echo "    ns list                Show your bindings"
echo "    ns --select            Take a screenshot now"
echo ""
echo "  ${B}Note:${NC} Restart your terminal or run:"
echo "    source ~/.bashrc"
