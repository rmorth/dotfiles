#!/usr/bin/env bash
set -euo pipefail

# Bootstrap script for dotfiles + desktop environment
# Assumes a fresh Arch-based install (CachyOS, EndeavourOS, etc.) with base + base-devel
#
# Install from anywhere:
#   bash <(curl -fsSL https://raw.githubusercontent.com/rmorth/dotfiles/main/setup.sh)
#
# Or with HTTPS (no SSH key yet):
#   DOTFILES_HTTPS=1 bash <(curl -fsSL https://raw.githubusercontent.com/rmorth/dotfiles/main/setup.sh)

DOTFILES_DIR="$HOME/dotfiles"
if [[ "${DOTFILES_HTTPS:-}" == "1" ]]; then
    DOTFILES_REPO="https://github.com/rmorth/dotfiles.git"
else
    DOTFILES_REPO="git@github.com:rmorth/dotfiles.git"
fi

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BOLD='\033[1m'
NC='\033[0m'

info()  { echo -e "${GREEN}[*]${NC} $1"; }
warn()  { echo -e "${YELLOW}[!]${NC} $1"; }
err()   { echo -e "${RED}[✗]${NC} $1"; }
ask()   { echo -en "${BOLD}[?]${NC} $1 [y/N] "; read -r ans < /dev/tty; [[ "$ans" =~ ^[Yy] ]]; }

# ---------------------------------------------------------------------------
# Packages
# ---------------------------------------------------------------------------

PACMAN_CORE=(
    # Desktop
    hyprland hyprlock hypridle hyprpaper hyprsunset hyprpm hyprpolkitagent
    xdg-desktop-portal-hyprland xorg-xwayland uwsm sddm
    quickshell fuzzel dunst wl-clipboard brightnessctl playerctl

    # Terminal & shell
    alacritty zsh tmux ruby

    # Editor
    neovim

    # CLI
    git git-delta ripgrep fzf zoxide btop plocate
    bat eza fd

    # Fonts
    ttf-jetbrains-mono-nerd ttf-meslo-nerd noto-fonts noto-fonts-cjk noto-fonts-emoji

    # Apps
    firefox mpv zeal dolphin speedcrunch

    # Media
    pipewire-alsa pipewire-pulse wireplumber
    gst-libav gst-plugin-pipewire gst-plugins-bad gst-plugins-ugly

    # Bluetooth
    bluez bluez-utils blueman

    # Networking
    networkmanager tailscale openssh

    # Misc
    polkit-kde-agent gnome-keyring ufw
)

AUR_PACKAGES=(
    fzf-tab
    grimblast-git
    satty
    hyprlauncher
    hyprshutdown
)

PACMAN_OPTIONAL=(
    # Gaming
    discord prismlauncher steam

    # Virtualization
    qemu-full virt-manager

    # Other
    freecad localsend openrgb ollama
)

FLATPAK_APPS=(
    com.spotify.Client
    com.obsproject.Studio
    com.bambulab.BambuStudio
    no.mifi.losslesscut
    it.mijorus.gearlever
)

ZSH_OMZ_PLUGINS=(
    zsh-autosuggestions
    zsh-syntax-highlighting
)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

has_cmd() { command -v "$1" &>/dev/null; }

ensure_paru() {
    if has_cmd paru; then return; fi
    info "Installing paru..."
    sudo pacman -S --needed --noconfirm base-devel git
    local tmpdir
    tmpdir=$(mktemp -d)
    git clone https://aur.archlinux.org/paru.git "$tmpdir/paru"
    (cd "$tmpdir/paru" && makepkg -si --noconfirm)
    rm -rf "$tmpdir"
}

# ---------------------------------------------------------------------------
# 1. Dotfiles
# ---------------------------------------------------------------------------

setup_dotfiles() {
    if ! has_cmd git; then
        info "Installing git..."
        sudo pacman -S --needed --noconfirm git
    fi

    if [[ -d "$DOTFILES_DIR" ]]; then
        info "Dotfiles repo already exists at $DOTFILES_DIR"
    else
        info "Cloning dotfiles bare repo..."
        if ! git clone --bare "$DOTFILES_REPO" "$DOTFILES_DIR" 2>/dev/null; then
            err "Clone failed. If you don't have SSH keys set up, run with:"
            err "  DOTFILES_HTTPS=1 bash <(curl -fsSL https://raw.githubusercontent.com/rmorth/dotfiles/main/setup.sh)"
            exit 1
        fi
    fi

    local config="git --git-dir=$DOTFILES_DIR --work-tree=$HOME"

    info "Checking out dotfiles..."
    if ! $config checkout 2>/dev/null; then
        warn "Checkout conflicts — these local files would be overwritten:"
        local conflicts
        conflicts=$($config checkout 2>&1 | grep -E "^\s+" | awk '{print $1}')
        echo ""
        for f in $conflicts; do
            echo -e "  ${YELLOW}$f${NC}"
            $config diff HEAD -- "$f" 2>/dev/null | head -20
            echo ""
        done
        if ask "Overwrite these files with your dotfiles?"; then
            $config checkout -f
        else
            err "Checkout aborted. Move or delete the conflicting files and re-run."
            exit 1
        fi
    fi

    $config config status.showUntrackedFiles no

    # Set up the 'config' alias for managing dotfiles
    if ! grep -q "alias config=" "$HOME/.zshrc" 2>/dev/null; then
        info "Adding 'config' alias (already in zsh/git.zsh)"
    fi

    info "Dotfiles checked out"
}

# ---------------------------------------------------------------------------
# 2. Packages
# ---------------------------------------------------------------------------

install_packages() {
    info "Installing core packages..."
    sudo pacman -S --needed "${PACMAN_CORE[@]}" < /dev/tty

    ensure_paru

    info "Installing AUR packages..."
    paru -S --needed "${AUR_PACKAGES[@]}" < /dev/tty

    if ask "Install optional packages? (gaming, virtualization, freecad, etc.)"; then
        sudo pacman -S --needed "${PACMAN_OPTIONAL[@]}" < /dev/tty
    fi
}

# ---------------------------------------------------------------------------
# 3. Shell
# ---------------------------------------------------------------------------

setup_shell() {
    if [[ "$SHELL" != *"zsh"* ]]; then
        info "Setting zsh as default shell..."
        chsh -s "$(which zsh)"
    else
        info "zsh is already the default shell"
    fi

    if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
        info "Installing oh-my-zsh..."
        RUNZSH=no KEEP_ZSHRC=yes \
            sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    else
        info "oh-my-zsh already installed"
    fi

    local custom="$HOME/.oh-my-zsh/custom/plugins"
    for plugin in "${ZSH_OMZ_PLUGINS[@]}"; do
        local sys_path="/usr/share/zsh/plugins/$plugin"
        local link="$custom/$plugin"
        if [[ -d "$sys_path" && ! -e "$link" ]]; then
            info "Linking $plugin from system packages..."
            ln -s "$sys_path" "$link"
        fi
    done

    if ! has_cmd oh-my-posh; then
        info "Installing oh-my-posh..."
        curl -s https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin"
    else
        info "oh-my-posh already installed"
    fi

    if ! has_cmd tmuxinator; then
        info "Installing tmuxinator..."
        gem install tmuxinator --user-install
    fi
}

# ---------------------------------------------------------------------------
# 4. Fonts
# ---------------------------------------------------------------------------

setup_fonts() {
    local font_dir="$HOME/.local/share/fonts"
    mkdir -p "$font_dir"

    if [[ ! -d "$font_dir/CommitMono" ]]; then
        info "Installing CommitMono Nerd Font..."
        local tmpdir
        tmpdir=$(mktemp -d)
        curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/CommitMono.tar.xz" \
            -o "$tmpdir/CommitMono.tar.xz"
        mkdir -p "$font_dir/CommitMono"
        tar xf "$tmpdir/CommitMono.tar.xz" -C "$font_dir/CommitMono"
        rm -rf "$tmpdir"
    fi

    if ! fc-list | grep -qi "Red Hat Display"; then
        info "Installing Red Hat fonts..."
        local tmpdir
        tmpdir=$(mktemp -d)
        curl -fsSL "https://github.com/RedHatOfficial/RedHatFont/archive/refs/heads/master.tar.gz" \
            -o "$tmpdir/redhat.tar.gz"
        tar xf "$tmpdir/redhat.tar.gz" -C "$tmpdir"
        mkdir -p "$font_dir/redhat"
        find "$tmpdir/RedHatFont-master/fonts" -name '*.otf' -exec cp {} "$font_dir/redhat/" \;
        rm -rf "$tmpdir"
    fi

    fc-cache -f
    info "Fonts installed"
}

# ---------------------------------------------------------------------------
# 5. Services
# ---------------------------------------------------------------------------

setup_services() {
    info "Enabling system services..."
    local system_services=(
        bluetooth
        NetworkManager
        sddm
        tailscaled
        ufw
    )
    for svc in "${system_services[@]}"; do
        sudo systemctl enable --now "$svc" 2>/dev/null || true
    done

    info "Enabling user services..."
    local user_services=(
        hyprpolkitagent
        wireplumber
        pipewire-pulse
    )
    for svc in "${user_services[@]}"; do
        systemctl --user enable "$svc" 2>/dev/null || true
    done
}

# ---------------------------------------------------------------------------
# 6. Flatpaks
# ---------------------------------------------------------------------------

setup_flatpaks() {
    if ! has_cmd flatpak; then
        info "Installing flatpak..."
        sudo pacman -S --needed --noconfirm flatpak
    fi

    if ! flatpak remote-list | grep -q flathub; then
        info "Adding flathub remote..."
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    fi

    if ask "Install flatpak apps? (Spotify, OBS, BambuStudio, etc.)"; then
        for app in "${FLATPAK_APPS[@]}"; do
            info "Installing $app..."
            flatpak install -y flathub "$app" 2>/dev/null || true
        done
    fi
}

# ---------------------------------------------------------------------------
# 7. Misc
# ---------------------------------------------------------------------------

setup_misc() {
    mkdir -p "$HOME/workspace" "$HOME/Pictures"

    if [[ ! -f "$HOME/.config/hypr/hyprpaper.conf" ]]; then
        warn "Wallpaper path in hyprpaper.conf may need updating — check ~/Pictures/"
    fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
    echo -e "${BOLD}Dotfiles Bootstrap${NC}"
    echo "---"

    setup_dotfiles
    install_packages
    setup_shell
    setup_fonts
    setup_services
    setup_flatpaks
    setup_misc

    echo ""
    info "Done! Log out and back in (or reboot) to pick up all changes."
    echo ""
    echo "  Post-setup notes:"
    echo "  - Wallpaper: place your wallpaper at ~/Pictures/dune-3.jpg"
    echo "    or update ~/.config/hypr/hyprpaper.conf"
    echo "  - Obsidian: download the AppImage to ~/AppImages/"
    echo "  - Neovim plugins will auto-install on first launch (lazy.nvim)"
    echo ""
}

main "$@"
