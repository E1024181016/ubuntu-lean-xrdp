# Ubuntu 精簡遠端桌面 VM 完整安裝流程

目標：Proxmox 上建一台**最省記憶體**的 Ubuntu，有 XFCE 桌面、Windows 遠端桌面（mstsc）可連、繁體中文、沒有 snap，適合長時間常駐執行桌面程式。

| 檔案 | 用途 |
|---|---|
| `ubuntu-lean-xrdp.sh` | 第一階段：桌面 + xrdp + 繁中 + 去 snap + 省記憶體優化 |
| `install-apps.sh` | 第二階段：Chrome + 安裝下載的 .deb / AppImage + 自動啟動 |

## 快速安裝（直接從 GitHub 下載）

裝好 Ubuntu Server 後，在 VM 裡（Proxmox Console 或 SSH）執行，**不用再從 Windows scp**：

```bash
# 第一階段（跑完後 sudo reboot）
wget -qO ~/ubuntu-lean-xrdp.sh https://raw.githubusercontent.com/E1024181016/ubuntu-lean-xrdp/main/ubuntu-lean-xrdp.sh && bash ~/ubuntu-lean-xrdp.sh
```

```bash
# 第二階段（mstsc 登入桌面後，在桌面的終端機執行）
wget -qO ~/install-apps.sh https://raw.githubusercontent.com/E1024181016/ubuntu-lean-xrdp/main/install-apps.sh && bash ~/install-apps.sh
```

> minimized 版若顯示 `wget: command not found`，先 `sudo apt install -y wget`。

## 📝 備註：文件中的替換符號

以下指令裡用 `<...>` 標示的部分，請換成你自己的值（**連同 `<` `>` 一起換掉**，不要保留角括號）：

| 符號 | 意思 | 範例 |
|---|---|---|
| `<使用者>` | 安裝 Ubuntu 時設定的登入帳號（Profile 畫面的 Username） | `user` |
| `<VM_IP>` | 這台 VM 的內網固定 IP | `192.168.1.101` |
| `<閘道IP>` | 路由器 IP（預設閘道） | `192.168.1.1` |
| `<網段>` | VM 所在網段，搭配 `/24` 使用 | `192.168.1.0` |
| `<腳本資料夾>` | Windows 上放 `.sh` 腳本的資料夾 | `D:\scripts` |

例如 `ssh <使用者>@<VM_IP>` 要改成 `ssh user@192.168.1.101`。

> 查詢方式：VM 裡執行 `ip -br a` 看 IP、`ip route` 看閘道（`default via` 後面那個）；Windows 執行 `ipconfig` 可看到同網段的預設閘道。

---

## 步驟 1：下載 ISO

下載 **Ubuntu Server 24.04 LTS**（不是 Desktop 版），上傳到 Proxmox 的 ISO 儲存區。

## 步驟 2：Proxmox 建立 VM

| 分頁 | 設定 |
|---|---|
| General | 名稱例如 `ubuntu-01` |
| OS | 選剛上傳的 ISO，Linux 6.x kernel |
| System | Machine `q35`、BIOS `SeaBIOS`、**勾 QEMU Agent** |
| Disks | Bus `VirtIO SCSI single`、20–32 GB、勾 **Discard**、**SSD emulation**、**IO thread** |
| CPU | 2 核，Type `host` |
| Memory | 2048 MB（Ballooning 保持開啟） |
| Network | Model `VirtIO` |

建好後開機，開 Console。

## 步驟 3：Ubuntu Server 安裝畫面

1. **Language**：English（中文環境之後由腳本設定）
2. **Keyboard**：English (US)
3. **Type of install**：選 **Ubuntu Server (minimized)**；不勾 third-party drivers
4. **Network**：選網卡（通常是 `ens18`）→ Edit IPv4 → Method 選 **Manual**
   - Subnet：`<網段>/24`
   - Address：`<VM_IP>`
   - Gateway：`<閘道IP>`
   - Name servers：`1.1.1.1,8.8.8.8`
   - Search domains：留空 → Save → Done
5. **Proxy**：留空
6. **Mirror**：預設（台灣鏡像）→ Done
7. **Storage**：Use an entire disk，**取消勾選「Set up this disk as an LVM group」**（不取消的話只會用到一半硬碟）
8. **Profile**：
   - Your name：隨意
   - Server name：小寫英文 / 數字 / `-`，例如 `ubuntu-01`
   - Username：`<使用者>`
   - Password：在 noVNC 裡慢慢打，注意 Caps Lock 與輸入法
9. **Ubuntu Pro**：Skip for now
10. **SSH**：**勾選 Install OpenSSH server**
11. **Featured snaps**：**全部不勾**
12. 裝完選 **Reboot Now**；若卡在 "remove installation medium"，到 Proxmox 把光碟退掉再按 Enter

## 步驟 4：第一次登入與更新（VM Console）

```bash
ip -br a                                       # 確認 IP
sudo apt update && sudo apt full-upgrade -y
sudo reboot
```

> 安裝時忘了設固定 IP → 見文末「附錄 A」。

## 步驟 5：執行第一階段腳本（直接從 GitHub 下載）

先從 Windows 用 SSH 連進 VM（這樣才能直接貼上指令；Proxmox noVNC 主控台不方便貼上長指令）：

```powershell
ssh <使用者>@<VM_IP>
```

連進去後貼上這一行，腳本會自動下載並執行：

```bash
wget -qO ~/ubuntu-lean-xrdp.sh https://raw.githubusercontent.com/E1024181016/ubuntu-lean-xrdp/main/ubuntu-lean-xrdp.sh && bash ~/ubuntu-lean-xrdp.sh
```

- 第一次 SSH 連線會問指紋 → 輸入 `yes`
- 會要求 VM 密碼與 sudo 密碼
- 出現紫/藍色框「Which services should be restarted?」→ 直接 Enter
- 看到「完成！請執行 sudo reboot 重開機」即結束，接著執行：

```bash
sudo reboot
```

> 備用方式（VM 連不上 GitHub 時）：從 Windows 用 scp 傳過去再執行
> ```powershell
> scp <腳本資料夾>\ubuntu-lean-xrdp.sh <使用者>@<VM_IP>:~/
> ssh -t <使用者>@<VM_IP> "bash ~/ubuntu-lean-xrdp.sh"
> ```

這支腳本做了什麼：移除 snap 並禁止裝回、QEMU Guest Agent、XFCE（不含 goodies）+ xrdp、繁中語系與字型、移除螢幕保護/電源管理等常駐小程式、停用 VM 用不到的服務、zram 壓縮記憶體、journald 只放記憶體、關閉視窗特效、ufw 有開就放行 3389。

## 步驟 6：遠端桌面連線

Windows 執行 `mstsc` → 連 `<VM_IP>` → Session 選 **Xorg** → 輸入帳號密碼。

應看到中文的 XFCE 桌面。檢查優化是否生效（桌面內開終端機）：

```bash
free -h
swapon --show                 # 應看到 /dev/zram0
```

## 步驟 7：準備安裝檔

把要常駐執行的程式的 Linux 安裝檔（`.deb` 或 `.AppImage`）放進 VM 的下載資料夾。

- 在 Windows 下載好再傳進去：
  ```powershell
  scp 安裝檔路徑 <使用者>@<VM_IP>:~/Downloads/
  ```
- 或等步驟 8 裝好 Chrome 後，在 VM 裡直接下載，再跑一次步驟 8 的腳本

## 步驟 8：執行第二階段腳本（直接從 GitHub 下載）

**在 mstsc 桌面裡**開終端機（不要用 SSH，預設瀏覽器設定需要桌面環境），貼上這一行：

```bash
wget -qO ~/install-apps.sh https://raw.githubusercontent.com/E1024181016/ubuntu-lean-xrdp/main/install-apps.sh && bash ~/install-apps.sh
```

> mstsc 預設會共用剪貼簿：在 Windows 複製，到 XFCE 終端機按 `Ctrl+Shift+V` 貼上。
>
> 備用方式（VM 連不上 GitHub 時）：`scp <腳本資料夾>\install-apps.sh <使用者>@<VM_IP>:~/`，再在桌面終端機執行 `bash ~/install-apps.sh`。

這支腳本做了什麼：
- 安裝 FUSE（AppImage 用）、系統匣圖示支援、gnome-keyring（保存登入狀態）
- 安裝 Google Chrome，並關閉「關閉後繼續在背景執行」
- 下載資料夾的 `.deb` 全部安裝，新程式自動加入登入啟動（Chrome 除外）
- `.AppImage` 搬到 `~/Apps`、加選單捷徑與自動啟動（自動加 `--no-sandbox`）

## 步驟 9：登入程式帳號

**登出 mstsc 再登入一次**，剛裝的程式會自動開啟，在程式裡登入帳號。

## 步驟 10：日常使用

- **離開時直接關閉 mstsc 視窗，不要按登出**：程式會繼續在背景跑
- **VM 重開機後**，用 mstsc 連進去一次，程式才會啟動，然後關視窗即可
- **更新系統**：`sudo apt update && sudo apt upgrade -y`（Chrome 會一起更新）
- **更新程式**：新版安裝檔放進下載資料夾，再跑一次 `bash ~/install-apps.sh`
- **取消某程式自動啟動**：`ls ~/.config/autostart`，刪掉對應的 `.desktop`
- **看記憶體**：`free -h; ps -eo rss,comm --sort=-rss | head -15`

---

## 附錄 A：裝好後才設定固定 IP

在 **Proxmox Console** 操作（不要用 SSH，改 IP 會斷線）：

```bash
ip -br a     # 查網卡名稱，例如 ens18
echo "network: {config: disabled}" | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
sudo rm -f /etc/netplan/*.yaml
cat <<'EOF' | sudo tee /etc/netplan/01-static.yaml
network:
  version: 2
  ethernets:
    ens18:
      dhcp4: false
      addresses: [<VM_IP>/24]
      routes:
        - to: default
          via: <閘道IP>
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
EOF
sudo chmod 600 /etc/netplan/01-static.yaml
sudo netplan try     # 沒問題按 Enter 確認；網路斷掉的話 120 秒後自動還原
```

固定 IP 要避開路由器 DHCP 發放的範圍，或在路由器設保留。

## 附錄 B：常見問題

| 狀況 | 處理 |
|---|---|
| scp 顯示 `No such file or directory`（本機檔案） | 確認是在放有腳本的那台電腦執行；先 `dir <腳本資料夾>` 檢查 |
| ssh 顯示 `REMOTE HOST IDENTIFICATION HAS CHANGED` | 同 IP 重灌過，執行 `ssh-keygen -R <VM_IP>` 再連 |
| mstsc 登入後黑畫面就斷線 | SSH 進去 `cat ~/.xsession`，內容應為 `xfce4-session` |
| 選單是英文 | 登出再登入一次 |
| 程式每次重開都要重新登入帳號 | 確認有裝 `gnome-keyring`（install-apps.sh 已包含），重新登入 |
| 程式縮到系統匣後不見 | 確認有裝 `libayatana-appindicator3-1`（install-apps.sh 已包含） |
| AppImage 打不開 | 在終端機執行 `~/Apps/檔名.AppImage --no-sandbox` 看錯誤訊息 |
| 記憶體不夠、很卡 | VM 改 2–3 GB；關掉不用的 Chrome；確認 `swapon --show` 有 zram |

## 第二台以後

重複步驟 2–10 即可；只要改 VM 名稱、Server name 和 IP（例如 `.102`、`.103`）。
