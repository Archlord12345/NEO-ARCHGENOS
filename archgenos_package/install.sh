#!/bin/bash

# =================================================================
# ArchGenOS Installation Script
# =================================================================

# --- Configuration ---

THEME_NAME="ArchGenOS"
ICON_THEME_NAME="ArchGenOS-Icons"
WALLPAPER_NAME="archgenos-wallpaper.png"

# --- Paths ---

# Source paths (relative to this script)
SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
SRC_THEME_DIR="$SCRIPT_DIR/dist/share/themes/Materia" # We'll copy the compiled theme
SRC_ICON_DIR="$SCRIPT_DIR/icons/papirus-icon-theme"
SRC_ASSETS_DIR="$SCRIPT_DIR/assets"
SRC_GDM_THEME="$SCRIPT_DIR/theme/gdm.css"

# Destination paths
DEST_THEMES_DIR="/usr/share/themes"
DEST_ICONS_DIR="/usr/share/icons"
DEST_BACKGROUNDS_DIR="/usr/share/backgrounds"
DEST_GDM_THEME="/etc/alternatives/gdm3.css"

# --- Functions ---

log() {
    echo "[INFO] $1"
}

error() {
    echo "[ERROR] $1" >&2
    exit 1
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root. Please use sudo."
    fi
}

get_real_user() {
    if [ -n "$SUDO_USER" ]; then
        echo "$SUDO_USER"
    elif [ -n "$PKEXEC_UID" ]; then
        id -un "$PKEXEC_UID"
    else
        logname
    fi
}

install_theme() {
    log "Installing GTK theme..."
    local dest_theme_path="$DEST_THEMES_DIR/$THEME_NAME"
    if [ ! -d "$SRC_THEME_DIR" ]; then
        error "Compiled Materia theme not found at '$SRC_THEME_DIR'. Cannot proceed."
    fi
    rm -rf "$dest_theme_path"
    cp -r "$SRC_THEME_DIR" "$dest_theme_path"

    # Rename the theme
    if [ -f "$dest_theme_path/index.theme" ]; then
        sed -i "s/Name=Materia/Name=$THEME_NAME/g" "$dest_theme_path/index.theme"
        sed -i "s/GtkTheme=Materia/GtkTheme=$THEME_NAME/g" "$dest_theme_path/index.theme"
    fi
    log "GTK theme '$THEME_NAME' installed."
}

install_icons() {
    log "Installing icon theme..."
    local dest_icon_path="$DEST_ICONS_DIR/$ICON_THEME_NAME"
    rm -rf "$dest_icon_path"
    cp -r "$SRC_ICON_DIR/Papirus" "$dest_icon_path" # We only need the main variant

    # Rename the icon theme
    if [ -f "$dest_icon_path/index.theme" ]; then
        sed -i "s/Name=Papirus/Name=$ICON_THEME_NAME/g" "$dest_icon_path/index.theme"
    fi

    # Apply custom folder color
    log "Applying custom folder color..."
    "$SCRIPT_DIR/icons/papirus-folders/papirus-folders" -C archgenos --theme "$dest_icon_path"

    log "Icon theme '$ICON_THEME_NAME' installed."
}

install_assets() {
    log "Installing assets..."
    mkdir -p "$DEST_BACKGROUNDS_DIR"
    cp "$SRC_ASSETS_DIR/wallpaper.png" "$DEST_BACKGROUNDS_DIR/$WALLPAPER_NAME"
    cp "$SRC_ASSETS_DIR/mascot.png" "/usr/share/pixmaps/archgenos-mascot.png"
    log "Assets installed."
}

install_gdm_theme() {
    log "Installing GDM theme..."
    if [ -f "$DEST_GDM_THEME" ]; then
        # Create a backup
        cp "$DEST_GDM_THEME" "${DEST_GDM_THEME}.bak"
        log "Backup of existing GDM theme created at ${DEST_GDM_THEME}.bak"
    fi
    cp "$SRC_GDM_THEME" "$DEST_GDM_THEME"
    log "GDM theme installed."
}

apply_settings() {
    local real_user
    real_user=$(get_real_user)
    if [ -z "$real_user" ] || [ "$real_user" == "root" ]; then
        log "Could not determine the real user. Skipping gsettings configuration."
        log "Please apply the theme manually using GNOME Tweaks or settings."
        return
    fi

    log "Applying settings for user '$real_user'..."

    # Export D-Bus address to apply settings from root
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$real_user")/bus"

    sudo -u "$real_user" gsettings set org.gnome.desktop.interface gtk-theme "$THEME_NAME"
    sudo -u "$real_user" gsettings set org.gnome.desktop.interface icon-theme "$ICON_THEME_NAME"
    sudo -u "$real_user" gsettings set org.gnome.desktop.background picture-uri "file://$DEST_BACKGROUNDS_DIR/$WALLPAPER_NAME"
    sudo -u "$real_user" gsettings set org.gnome.desktop.background picture-uri-dark "file://$DEST_BACKGROUNDS_DIR/$WALLPAPER_NAME"

    log "Desktop settings applied."
}


# --- Main Execution ---

main() {
    check_root
    install_theme
    install_icons
    install_assets
    install_gdm_theme
    apply_settings
    log "Installation complete! Please log out and log back in to see all changes."
}

main "$@"
