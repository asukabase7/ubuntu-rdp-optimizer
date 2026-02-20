#!/bin/bash
# iPad RDP 快適化設定スクリプト

echo "[1/4] ディスプレイ設定 (Text Scaling 1.25)..."
gsettings set org.gnome.mutter experimental-features "['scale-monitor-framebuffer']"
gsettings set org.gnome.desktop.interface text-scaling-factor 1.25

echo "[2/4] キーボードマッピング (Command -> Super)..."
gsettings set org.gnome.desktop.input-sources xkb-options "['altwin:meta_win']"

echo "[3/4] マウス加速無効化 (Flat Profile)..."
gsettings set org.gnome.desktop.peripherals.mouse accel-profile 'flat'
gsettings set org.gnome.desktop.peripherals.mouse speed 0.3

echo "[4/4] スリープ・ロックの無効化..."
gsettings set org.gnome.desktop.session idle-delay 0
gsettings set org.gnome.desktop.screensaver lock-enabled false
gsettings set org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'

echo "✔ 設定完了！再ログイン後に全ての変更が反映されます。"
