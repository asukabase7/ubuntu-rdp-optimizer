# Ubuntu 24.04 GNOME Remote Desktop (RDP) Setup & UX Optimizer

Ubuntu 24.04 (Noble Numbat) における GNOME Remote Desktop (RDP) の自作証明書適用と、iPad / タブレット環境向け UX 最適化スクリプトのセットアップガイドです。

---

## 目次

- [概要](#概要)
- [動作環境](#動作環境)
- [発生した問題](#発生した問題)
- [原因分析](#原因分析)
- [解決手順](#解決手順)
  - [1. 証明書の配置と権限設定](#1-証明書の配置と権限設定)
  - [2. grdctl への証明書適用](#2-grdctl-への証明書適用)
  - [3. UX 最適化スクリプトの実行](#3-ux-最適化スクリプトの実行)
- [スクリプト詳細](#スクリプト詳細)
- [補足・トラブルシューティング](#補足トラブルシューティング)

---

## 概要

GNOME Remote Desktop は Ubuntu 22.04 以降で標準搭載された RDP サーバー実装です。Ubuntu 24.04 では `gnome-remote-desktop-daemon` のサービスモデルが **systemd `--user` セッションサービス** として動作するよう変更されており、証明書ファイルの読み取り権限に関して従来とは異なる注意点が生じます。

本リポジトリは以下を提供します。

- 証明書エラーの根本原因と解決手順のドキュメント
- HiDPI 表示・キーボードマッピング・省電力設定を一括適用する `optimize_rdp.sh`

---

## 動作環境

| 項目 | バージョン |
|---|---|
| OS | Ubuntu 24.04 LTS (Noble Numbat) |
| デスクトップ | GNOME 46 |
| RDP サーバー | gnome-remote-desktop 46.x |
| OpenSSL | 3.0.x |
| 接続クライアント例 | Microsoft Remote Desktop (iPad / macOS / Windows) |

---

## 発生した問題

`grdctl` で自己署名証明書（PEM 形式）を適用した際、以下のエラーが発生し接続が確立されませんでした。

```
[ERROR][com.freerdp.crypto] - [x509_utils_from_pem]: BIO_new failed
```

このエラーは FreeRDP ライブラリが TLS ハンドシェイク中に証明書ファイルの読み込みに失敗したことを示しています。

---

## 原因分析

### 1. ファイル権限の不足

`openssl` コマンドで生成した証明書・秘密鍵ファイルは、デフォルトでは **root 所有かつ `600` / `644`** の権限になる場合があります。  
Ubuntu 24.04 では `gnome-remote-desktop-daemon` は **一般ユーザー権限のセッションプロセス**（`systemd --user` 配下）として動作するため、root が所有するファイルをそのままでは読み取れません。

```
# 問題のある状態の例
-rw------- 1 root root  1704 server.key   # daemon から読めない
-rw-r--r-- 1 root root  1074 server.crt
```

### 2. Ubuntu 24.04 におけるサービスアーキテクチャの変更

| Ubuntu バージョン | gnome-remote-desktop の動作モデル |
|---|---|
| 22.04 (Jammy) | システムサービス（root 権限で動作するケースあり） |
| 24.04 (Noble) | `systemd --user` セッションサービスに完全移行 |

Noble Numbat からはデーモンが **ログインユーザーの UID/GID** で動作するため、証明書ファイルの所有者・読み取り権限をそのユーザーに合わせる必要があります。

### 3. OpenSSL 3.0 の仕様

Ubuntu 24.04 に同梱される OpenSSL 3.0 では、一部の旧形式 PEM（PKCS#1 RSA 鍵など）の扱いが変化しています。FreeRDP の `BIO_new` エラーは権限問題に加え、OpenSSL 3.0 で非推奨となった API 経由でのファイルオープン失敗にも起因することがあります。証明書生成時は明示的に `-nodes` や `-newkey rsa:2048` を指定し、**PKCS#8 / PEM 形式**で出力することを推奨します。

---

## 解決手順

### 1. 証明書の配置と権限設定

gnome-remote-desktop が読み取れる公式ディレクトリ `/etc/gnome-remote-desktop/` に証明書を配置し、所有権をログインユーザーに変更します。

```bash
# 証明書ディレクトリが存在しない場合は作成
sudo mkdir -p /etc/gnome-remote-desktop

# 自己署名証明書の生成（OpenSSL 3.0 対応）
sudo openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout /etc/gnome-remote-desktop/server.key \
  -out    /etc/gnome-remote-desktop/server.crt \
  -days 3650 \
  -subj "/CN=$(hostname)"

# 所有権をログインユーザーに変更（重要）
sudo chown $USER:$USER /etc/gnome-remote-desktop/server.key
sudo chown $USER:$USER /etc/gnome-remote-desktop/server.crt

# 秘密鍵は所有者のみ読み取り可能に制限
sudo chmod 600 /etc/gnome-remote-desktop/server.key
sudo chmod 644 /etc/gnome-remote-desktop/server.crt
```

> **ポイント**: `chown $USER:$USER` によって `gnome-remote-desktop-daemon`（= あなたのユーザー）が証明書を読めるようになります。

### 2. grdctl への証明書適用

```bash
grdctl rdp set-tls-cert /etc/gnome-remote-desktop/server.crt
grdctl rdp set-tls-key  /etc/gnome-remote-desktop/server.key
grdctl rdp enable

# サービスの再起動
systemctl --user restart gnome-remote-desktop
```

適用後、接続クライアント側で証明書の指紋を確認・信頼済みに設定してください。

### 3. UX 最適化スクリプトの実行

```bash
# リポジトリをクローンまたはファイルをダウンロード後
chmod +x optimize_rdp.sh
./optimize_rdp.sh
```

スクリプトは再実行しても冪等です（`gsettings set` は上書き）。設定を元に戻したい場合は `gsettings reset <key>` を使用してください。

---

## スクリプト詳細

`optimize_rdp.sh` が適用する設定の一覧です。

| ステップ | 対象設定キー | 設定値 | 目的 |
|---|---|---|---|
| 1/4 | `org.gnome.mutter experimental-features` | `scale-monitor-framebuffer` | HiDPI（フラクショナルスケーリング）有効化 |
| 1/4 | `org.gnome.desktop.interface text-scaling-factor` | `1.25` | テキストを 125% にスケール（iPad Retina 向け） |
| 2/4 | `org.gnome.desktop.input-sources xkb-options` | `altwin:meta_win` | Command キーを Super（Windows キー）にマッピング |
| 3/4 | `org.gnome.desktop.peripherals.mouse accel-profile` | `flat` | マウス加速無効化（ポインター精度の向上） |
| 3/4 | `org.gnome.desktop.peripherals.mouse speed` | `0.3` | マウス速度調整 |
| 4/4 | `org.gnome.desktop.session idle-delay` | `0` | 自動スリープ無効化 |
| 4/4 | `org.gnome.desktop.screensaver lock-enabled` | `false` | スクリーンロック無効化 |
| 4/4 | `org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type` | `nothing` | AC 接続中の自動サスペンド無効化 |

> **注意**: スクリーンロック無効化はセキュリティリスクになります。信頼できるネットワーク環境でのみ使用してください。

---

## 補足・トラブルシューティング

### gnome-remote-desktop の状態確認

```bash
# サービスの状態確認
systemctl --user status gnome-remote-desktop

# リアルタイムログの確認（証明書読み込みエラーの詳細も表示される）
journalctl --user -u gnome-remote-desktop -f
```

### 証明書の指紋確認

```bash
openssl x509 -in /etc/gnome-remote-desktop/server.crt -fingerprint -sha256 -noout
```

クライアント側でこの指紋と照合することで、中間者攻撃（MITM）を防ぎます。

### gsettings の設定リセット

```bash
# text-scaling-factor をデフォルト値に戻す
gsettings reset org.gnome.desktop.interface text-scaling-factor

# スクリーンロックを元に戻す
gsettings reset org.gnome.desktop.screensaver lock-enabled
```

### ファイアウォール設定（ufw）

```bash
# RDP ポート (3389) を許可
sudo ufw allow 3389/tcp
sudo ufw reload
```

---

## ライセンス

MIT License — 詳細は [LICENSE](LICENSE) ファイルを参照してください。

---

*Tested on Ubuntu 24.04 LTS (Noble Numbat) / GNOME 46 / gnome-remote-desktop 46.x*
