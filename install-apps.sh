#!/bin/bash
# 第二階段：裝 Chrome + 安裝「下載」資料夾裡的 .deb / .AppImage + 設定登入自動啟動
# 用法：先用 mstsc 登入過一次桌面、把安裝檔下載好，再以一般使用者執行：bash install-apps.sh
set -e

if [ "$EUID" -eq 0 ]; then
  echo "請用一般使用者執行（不要 sudo），腳本內部會自己呼叫 sudo。"
  exit 1
fi

AUTOSTART=~/.config/autostart
APPDIR=~/Apps
mkdir -p "$AUTOSTART" "$APPDIR" ~/.local/share/applications

echo "==> 1. 基本相依：wget、AppImage 用的 FUSE、系統匣圖示、登入資訊保存"
sudo apt update
sudo apt install -y wget libayatana-appindicator3-1 gnome-keyring
sudo apt install -y libfuse2t64 2>/dev/null || sudo apt install -y libfuse2

echo "==> 2. Google Chrome"
if ! command -v google-chrome >/dev/null 2>&1; then
  wget -q --show-progress -O /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
  sudo apt install -y /tmp/chrome.deb
  rm -f /tmp/chrome.deb
else
  echo "    已安裝，略過"
fi
# 關掉 Chrome 關閉後仍在背景執行（省記憶體）
sudo mkdir -p /etc/opt/chrome/policies/managed
echo '{ "BackgroundModeEnabled": false }' | sudo tee /etc/opt/chrome/policies/managed/lean.json >/dev/null
# 設為預設瀏覽器（在 mstsc 桌面裡執行才會生效，失敗不影響）
xdg-settings set default-web-browser google-chrome.desktop 2>/dev/null || true

echo "==> 3. 找下載資料夾"
DL=""
for d in ~/下載 ~/Downloads; do [ -d "$d" ] && DL="$d" && break; done
if [ -z "$DL" ]; then
  echo "    找不到 ~/下載 或 ~/Downloads，略過安裝檔步驟。"
else
  echo "    使用 $DL"
  shopt -s nullglob

  echo "==> 4. 安裝 .deb，並把新出現的程式加入自動啟動"
  ls /usr/share/applications/*.desktop 2>/dev/null | sort > /tmp/apps_before.txt
  for f in "$DL"/*.deb; do
    echo "    安裝 $(basename "$f")"
    sudo apt install -y "$f"
  done
  ls /usr/share/applications/*.desktop 2>/dev/null | sort > /tmp/apps_after.txt
  for desk in $(comm -13 /tmp/apps_before.txt /tmp/apps_after.txt); do
    case "$(basename "$desk")" in google-chrome*) continue ;; esac
    cp "$desk" "$AUTOSTART/"
    echo "    已加入自動啟動：$(basename "$desk")"
  done
  rm -f /tmp/apps_before.txt /tmp/apps_after.txt

  echo "==> 5. AppImage：搬到 ~/Apps、加選單捷徑、加入自動啟動"
  for f in "$DL"/*.AppImage "$DL"/*.appimage; do
    base=$(basename "$f")
    mv "$f" "$APPDIR/"
    chmod +x "$APPDIR/$base"
    # 名稱取檔名第一段，例如 MyApp-1.2.3.AppImage -> MyApp
    name=$(echo "$base" | sed -E 's/[-_ ]?[vV]?[0-9].*$//; s/\.[Aa]pp[Ii]mage$//')
    [ -z "$name" ] && name="${base%.*}"
    # Ubuntu 24.04 的 AppArmor 會擋 Electron AppImage 的沙箱，所以加 --no-sandbox
    cat > ~/.local/share/applications/"$name".desktop <<EOF
[Desktop Entry]
Type=Application
Name=$name
Exec="$APPDIR/$base" --no-sandbox
Terminal=false
Categories=Network;
EOF
    cp ~/.local/share/applications/"$name".desktop "$AUTOSTART/"
    echo "    $base -> $APPDIR，已加入選單與自動啟動（名稱：$name）"
  done
fi

echo
echo "完成！登出 mstsc 再登入一次（或重開機後連一次），自動啟動就會生效。"
echo "自動啟動清單：ls ~/.config/autostart  （不想自動啟動的，刪掉對應的 .desktop 即可）"
