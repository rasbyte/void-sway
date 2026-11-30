#!/usr/bin/env bash
# Void Linux -> modern Sway desktop (runit, no systemd)
# Stack: sway + waybar + fuzzel (launcher) + Thunar (files) + foot + mako
# Usage:  sudo bash install.sh
#   or:   su -c 'bash install.sh YOURUSERNAME'
set -euo pipefail

[ "$EUID" -eq 0 ] || { echo "Run as root (sudo or su)."; exit 1; }
TARGET_USER="${SUDO_USER:-${1:-}}"
if [ -z "$TARGET_USER" ] || ! id "$TARGET_USER" >/dev/null 2>&1; then
  echo "Usage: bash $0 <username>"; exit 1
fi
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
CFG="$USER_HOME/.config"

echo ">>> [1/8] Updating system"
xbps-install -Syu -y

echo ">>> [2/8] Installing packages"
xbps-install -y \
  sway swaybg swayidle swaylock waybar fuzzel foot mako \
  grim slurp wl-clipboard brightnessctl xorg-server-xwayland \
  Thunar thunar-volman tumbler gvfs udisks2 adwaita-icon-theme xdg-utils \
  dbus elogind polkit \
  xdg-desktop-portal xdg-desktop-portal-wlr xdg-desktop-portal-gtk xdg-user-dirs \
  pipewire wireplumber alsa-pipewire \
  mesa-dri vulkan-loader \
  noto-fonts-ttf noto-fonts-emoji dejavu-fonts-ttf

echo ">>> [3/8] GPU drivers"
for v in /sys/class/drm/card*/device/vendor; do
  [ -r "$v" ] || continue
  case "$(cat "$v")" in
    0x8086) echo "Intel GPU"; xbps-install -y mesa-vulkan-intel intel-video-accel ;;
    0x1002) echo "AMD GPU";   xbps-install -y mesa-vulkan-radeon mesa-vaapi mesa-vdpau ;;
    0x10de) echo "NVIDIA GPU: using open-source nouveau (mesa-dri)" ;;
  esac
done

echo ">>> [4/8] Services and groups"
for s in dbus elogind; do
  [ -e "/var/service/$s" ] || ln -s "/etc/sv/$s" /var/service/
done
usermod -aG video,audio "$TARGET_USER"

echo ">>> [5/8] PipeWire audio wiring"
mkdir -p /etc/pipewire/pipewire.conf.d /etc/alsa/conf.d
ln -sf /usr/share/examples/wireplumber/10-wireplumber.conf /etc/pipewire/pipewire.conf.d/10-wireplumber.conf
ln -sf /usr/share/examples/pipewire/20-pipewire-pulse.conf /etc/pipewire/pipewire.conf.d/20-pipewire-pulse.conf
[ -e /usr/share/alsa/alsa.conf.d/50-pipewire.conf ] && \
  ln -sf /usr/share/alsa/alsa.conf.d/50-pipewire.conf /etc/alsa/conf.d/50-pipewire.conf
[ -e /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf ] && \
  ln -sf /usr/share/alsa/alsa.conf.d/99-pipewire-default.conf /etc/alsa/conf.d/99-pipewire-default.conf

echo ">>> [6/8] Writing configs (existing ones are backed up as .bak)"
mkdir -p "$CFG"/{sway,waybar,fuzzel,foot,mako,gtk-3.0,xdg-desktop-portal} "$USER_HOME/Pictures"

write() {  # write <path> ; content from stdin
  [ -f "$1" ] && cp -f "$1" "$1.bak"
  cat > "$1"
}

write "$CFG/sway/config" <<'EOF'
# ---------- Modern minimal Sway ----------
set $mod Mod4
set $term foot
set $menu fuzzel
set $files thunar

font pango:Noto Sans 10

# Look: thin borders, gaps, dark palette
default_border pixel 2
default_floating_border pixel 2
smart_borders on
gaps inner 8
gaps outer 4
client.focused          #b4befe #1e1e2e #cdd6f4 #b4befe #b4befe
client.focused_inactive #45475a #1e1e2e #cdd6f4 #45475a #45475a
client.unfocused        #313244 #1e1e2e #6c7086 #313244 #313244
client.urgent           #f38ba8 #1e1e2e #cdd6f4 #f38ba8 #f38ba8

output * bg #1e1e2e solid_color

# Input
input type:keyboard {
    xkb_layout us
}
input type:touchpad {
    tap enabled
    natural_scroll enabled
    dwt enabled
}

# Startup
exec dbus-update-activation-environment WAYLAND_DISPLAY SWAYSOCK XDG_CURRENT_DESKTOP=sway
exec pipewire
exec mako
exec waybar
exec swayidle -w \
    timeout 300 'swaylock -f -c 1e1e2e' \
    timeout 600 'swaymsg "output * power off"' \
    resume 'swaymsg "output * power on"' \
    before-sleep 'swaylock -f -c 1e1e2e'

# Apps
bindsym $mod+Return exec $term
bindsym $mod+space exec $menu
bindsym $mod+e exec $files
bindsym $mod+Escape exec swaylock -f -c 1e1e2e

# Windows
bindsym $mod+q kill
bindsym $mod+f fullscreen
bindsym $mod+v floating toggle
bindsym $mod+Shift+r reload
bindsym $mod+Shift+e exec swaynag -t warning -m 'Exit Sway?' -B 'Yes, exit' 'swaymsg exit'
floating_modifier $mod normal

# Focus / move (vim keys + arrows)
bindsym $mod+h focus left
bindsym $mod+j focus down
bindsym $mod+k focus up
bindsym $mod+l focus right
bindsym $mod+Left focus left
bindsym $mod+Down focus down
bindsym $mod+Up focus up
bindsym $mod+Right focus right
bindsym $mod+Shift+h move left
bindsym $mod+Shift+j move down
bindsym $mod+Shift+k move up
bindsym $mod+Shift+l move right
bindsym $mod+Shift+Left move left
bindsym $mod+Shift+Down move down
bindsym $mod+Shift+Up move up
bindsym $mod+Shift+Right move right

# Layout
bindsym $mod+b splith
bindsym $mod+n splitv
bindsym $mod+w layout tabbed
bindsym $mod+s layout toggle split

# Workspaces
bindsym $mod+1 workspace number 1
bindsym $mod+2 workspace number 2
bindsym $mod+3 workspace number 3
bindsym $mod+4 workspace number 4
bindsym $mod+5 workspace number 5
bindsym $mod+6 workspace number 6
bindsym $mod+7 workspace number 7
bindsym $mod+8 workspace number 8
bindsym $mod+9 workspace number 9
bindsym $mod+Shift+1 move container to workspace number 1
bindsym $mod+Shift+2 move container to workspace number 2
bindsym $mod+Shift+3 move container to workspace number 3
bindsym $mod+Shift+4 move container to workspace number 4
bindsym $mod+Shift+5 move container to workspace number 5
bindsym $mod+Shift+6 move container to workspace number 6
bindsym $mod+Shift+7 move container to workspace number 7
bindsym $mod+Shift+8 move container to workspace number 8
bindsym $mod+Shift+9 move container to workspace number 9

# Resize mode
mode "resize" {
    bindsym h resize shrink width 40px
    bindsym j resize grow height 40px
    bindsym k resize shrink height 40px
    bindsym l resize grow width 40px
    bindsym Return mode "default"
    bindsym Escape mode "default"
}
bindsym $mod+r mode "resize"

# Media keys
bindsym XF86AudioRaiseVolume exec wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
bindsym XF86AudioLowerVolume exec wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
bindsym XF86AudioMute exec wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
bindsym XF86MonBrightnessUp exec brightnessctl set 5%+
bindsym XF86MonBrightnessDown exec brightnessctl set 5%-

# Screenshots: Print = region to clipboard, Shift+Print = region to ~/Pictures
bindsym Print exec grim -g "$(slurp)" - | wl-copy
bindsym Shift+Print exec grim -g "$(slurp)" ~/Pictures/shot-$(date +%F_%H-%M-%S).png
EOF

write "$CFG/waybar/config.jsonc" <<'EOF'
{
  "layer": "top",
  "position": "top",
  "height": 34,
  "margin-top": 6,
  "margin-left": 8,
  "margin-right": 8,
  "spacing": 10,
  "modules-left": ["sway/workspaces", "sway/mode"],
  "modules-center": ["clock"],
  "modules-right": ["pulseaudio", "network", "battery", "tray"],
  "sway/workspaces": { "disable-scroll": true, "all-outputs": true },
  "clock": { "format": "{:%a %d %b  %H:%M}" },
  "pulseaudio": {
    "format": "vol {volume}%",
    "format-muted": "muted",
    "on-click": "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"
  },
  "network": {
    "format-wifi": "{essid} {signalStrength}%",
    "format-ethernet": "wired",
    "format-disconnected": "offline"
  },
  "battery": {
    "states": { "warning": 30, "critical": 15 },
    "format": "bat {capacity}%",
    "format-charging": "chg {capacity}%"
  },
  "tray": { "spacing": 8 }
}
EOF

write "$CFG/waybar/style.css" <<'EOF'
* {
  font-family: "Noto Sans";
  font-size: 13px;
  border: none;
  min-height: 0;
}
window#waybar {
  background: transparent;
  color: #cdd6f4;
}
.modules-left, .modules-center, .modules-right {
  background: rgba(30, 30, 46, 0.92);
  border-radius: 14px;
  padding: 2px 8px;
}
#workspaces button {
  padding: 0 8px;
  color: #6c7086;
  border-radius: 10px;
  background: transparent;
}
#workspaces button.focused {
  color: #1e1e2e;
  background: #b4befe;
}
#workspaces button.urgent { background: #f38ba8; color: #1e1e2e; }
#clock, #pulseaudio, #network, #battery, #tray, #mode { padding: 0 6px; }
#battery.warning { color: #f9e2af; }
#battery.critical { color: #f38ba8; }
#network.disconnected, #pulseaudio.muted { color: #6c7086; }
EOF

write "$CFG/fuzzel/fuzzel.ini" <<'EOF'
[main]
font=Noto Sans:size=12
terminal=foot
prompt=">  "
width=36
lines=10
horizontal-pad=22
vertical-pad=16
inner-pad=10
icons-enabled=no

[colors]
background=1e1e2ef2
text=cdd6f4ff
prompt=b4befeff
input=cdd6f4ff
match=f5c2e7ff
selection=45475aff
selection-text=cdd6f4ff
selection-match=f5c2e7ff
border=b4befeff

[border]
width=2
radius=16
EOF

write "$CFG/foot/foot.ini" <<'EOF'
[main]
font=DejaVu Sans Mono:size=11
pad=12x12

[colors]
background=1e1e2e
foreground=cdd6f4
regular0=45475a
regular1=f38ba8
regular2=a6e3a1
regular3=f9e2af
regular4=89b4fa
regular5=f5c2e7
regular6=94e2d5
regular7=bac2de
bright0=585b70
bright1=f38ba8
bright2=a6e3a1
bright3=f9e2af
bright4=89b4fa
bright5=f5c2e7
bright6=94e2d5
bright7=a6adc8
EOF

write "$CFG/mako/config" <<'EOF'
font=Noto Sans 11
background-color=#1e1e2e
text-color=#cdd6f4
border-color=#b4befe
border-size=2
border-radius=12
padding=12
margin=12
default-timeout=5000
EOF

write "$CFG/gtk-3.0/settings.ini" <<'EOF'
[Settings]
gtk-application-prefer-dark-theme=1
gtk-icon-theme-name=Adwaita
gtk-font-name=Noto Sans 10
EOF

write "$CFG/xdg-desktop-portal/sway-portals.conf" <<'EOF'
[preferred]
default=wlr;gtk
EOF

echo ">>> [7/8] Auto-start Sway on TTY1 login"
BP="$USER_HOME/.bash_profile"
if [ ! -f "$BP" ]; then
  echo '[ -f ~/.bashrc ] && . ~/.bashrc' > "$BP"
fi
if ! grep -q "### sway-autostart ###" "$BP"; then
cat >> "$BP" <<'EOF'

### sway-autostart ###
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = "/dev/tty1" ]; then
  export XDG_CURRENT_DESKTOP=sway
  export XDG_SESSION_TYPE=wayland
  export MOZ_ENABLE_WAYLAND=1
  exec dbus-run-session sway
fi
EOF
fi

echo ">>> [8/8] Fixing ownership and user dirs"
chown -R "$TARGET_USER":"$TARGET_USER" "$CFG" "$BP" "$USER_HOME/Pictures"
su - "$TARGET_USER" -c 'xdg-user-dirs-update' || true

cat <<'EOF'

==========================================================
 Done. Now reboot:   reboot
 Log in on TTY1 and Sway starts automatically.

 Super+Enter  terminal        Super+Space  launcher (fuzzel)
 Super+E      files (Thunar)  Super+Q      close window
 Super+F      fullscreen      Super+V      float toggle
 Super+1..9   workspaces      Super+Esc    lock
 Super+Shift+R reload config  Super+Shift+E exit
 Print        screenshot to clipboard
==========================================================
EOF
