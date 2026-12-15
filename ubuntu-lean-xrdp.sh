#!/bin/bash
# Ubuntu 精簡桌面 + xrdp（mstsc 可連）+ 繁中 + 去 snap + 省記憶體
# 用法：以「一般使用者」身分執行（會用到 sudo）：bash ubuntu-lean-xrdp.sh
set -e

if [ "$EUID" -eq 0 ]; then
  echo "請用一般使用者執行（不要 sudo），腳本內部會自己呼叫 sudo。"
  exit 1
fi

echo "==> 1. 移除 snap（先移除 snap 套件，再 purge snapd）"
if command -v snap >/dev/null 2>&1; then
  # 先移除應用與主題類 snap，base/core 最後由 purge 一併清掉
  for s in $(snap list 2>/dev/null | awk 'NR>1{print $1}' | grep -vE '^(core[0-9]*|snapd|bare)$'); do
    sudo snap remove --purge "$s" || true
  done
fi
sudo apt purge -y snapd 2>/dev/null || true
sudo rm -rf ~/snap /snap /var/snap /var/lib/snapd /var/cache/snapd
cat <<'EOF' | sudo tee /etc/apt/preferences.d/nosnap.pref >/dev/null
Package: snapd
Pin: release a=*
Pin-Priority: -10
EOF

echo "==> 2. QEMU Guest Agent"
sudo apt update
sudo apt install -y qemu-guest-agent
sudo systemctl enable --now qemu-guest-agent || true   # 部分版本為 static unit，enable 會回非 0

echo "==> 3. XFCE（不裝 xfce4-goodies）+ xrdp"
sudo apt install -y xfce4 xfce4-terminal dbus-x11 xrdp xorgxrdp
echo "xfce4-session" > ~/.xsession
sudo adduser xrdp ssl-cert
sudo systemctl enable xrdp

echo "==> 4. 繁體中文"
sudo apt install -y language-pack-zh-hant language-pack-zh-hant-base fonts-noto-cjk locales
sudo locale-gen zh_TW.UTF-8
sudo update-locale LANG=zh_TW.UTF-8   # 不設 LC_ALL，避免蓋掉所有 LC_* 造成怪問題

echo "==> 5. 移除用不到的常駐小程式（螢幕保護/電源管理/藍牙/印表機等）"
for p in xfce4-screensaver light-locker xfce4-power-manager blueman \
         system-config-printer xiccd update-notifier; do
  if dpkg -s "$p" >/dev/null 2>&1; then sudo apt purge -y "$p"; fi
done

echo "==> 6. 停用 VM 用不到的服務"
for svc in ModemManager multipathd multipathd.socket apport fwupd packagekit \
           cups cups-browsed bluetooth avahi-daemon avahi-daemon.socket; do
  sudo systemctl disable --now "$svc" 2>/dev/null || true
done

echo "==> 7. zram（壓縮記憶體，Electron 常駐程式效果明顯）"
sudo apt install -y zram-tools
printf 'ALGO=zstd\nPERCENT=50\nPRIORITY=100\n' | sudo tee /etc/default/zramswap >/dev/null
echo "vm.swappiness=150" | sudo tee /etc/sysctl.d/99-zram.conf >/dev/null
sudo sysctl -p /etc/sysctl.d/99-zram.conf >/dev/null
sudo systemctl restart zramswap

echo "==> 8. journald 只放記憶體、上限 16M"
sudo mkdir -p /etc/systemd/journald.conf.d
printf '[Journal]\nStorage=volatile\nRuntimeMaxUse=16M\n' | sudo tee /etc/systemd/journald.conf.d/lean.conf >/dev/null

echo "==> 9. 關閉 XFCE 視窗特效（compositing）"
XFWM=~/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
mkdir -p "$(dirname "$XFWM")"
if [ -f "$XFWM" ]; then
  sed -i 's|name="use_compositing" type="bool" value="true"|name="use_compositing" type="bool" value="false"|' "$XFWM"
else
  cat > "$XFWM" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
EOF
fi

echo "==> 10. 防火牆（有開 ufw 才處理）"
if command -v ufw >/dev/null 2>&1 && sudo ufw status | grep -q "Status: active"; then
  sudo ufw allow 3389/tcp
fi

echo "==> 11. 清理"
sudo apt autoremove --purge -y
sudo apt clean

echo
echo "完成！請執行 sudo reboot 重開機，之後用 mstsc 連線。"
echo "檢查記憶體：free -h; ps -eo rss,comm --sort=-rss | head -15"
