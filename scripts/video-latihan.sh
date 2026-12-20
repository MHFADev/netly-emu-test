#!/usr/bin/env bash
# LATIHAN video topologi Netly 2.1.7 (540x960@240) — fase dump untuk
# membuktikan semua langkah + mencatat koordinat tap persis (test.log)
# buat skrip rekam tap-mentah. Dari workspace kosong, tanpa import .npt.
# Topologi: Router2911 - Switch2960 - DNS/Mail/DHCP/Web server,
# PC static, AP Netly-WiFi, HP wireless+DHCP. IP 192.168.1.0/24.
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
dump() { adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb exec-out cat /sdcard/ui.xml > "shots/$1.xml" 2>/dev/null; echo "DUMP $1"; }
step() { echo "STEP $(date +%s) $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-2}"; }
tap_text() {
  local label="$1" wait_s="${2:-2}"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes=[]
for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1), m.group(2), m))
nodes.sort(key=lambda n: 0 if label.lower() in (n[0].strip().lower(), n[1].strip().lower()) else 1)
for text, desc, m in nodes:
    if label.lower() in text.lower() or label.lower() in desc.lower():
        x = (int(m.group(3)) + int(m.group(5))) // 2
        y = (int(m.group(4)) + int(m.group(6))) // 2
        print(x, y); break
PY
)
  if [ -n "$coords" ]; then echo "TAP_TEXT '$label' -> $coords"; adb shell input tap $coords; else echo "TAP_TEXT GAGAL '$label' tidak ketemu"; fi
  sleep "$wait_s"
}
has_text() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  grep -q "$1" /tmp/ui.xml
}
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep 1; }
key() { echo "KEY $1"; adb shell input keyevent "$1"; sleep "${2:-1}"; }
swipe() { echo "SWIPE $1 $2 $3 $4"; adb shell input swipe "$1" "$2" "$3" "$4" 350; sleep 2; }
# Gulir sheet/dialog ke bawah sampai label ketemu (maks 6x).
scroll_find() {
  local label="$1" i
  for i in 1 2 3 4 5 6; do
    if has_text "$label"; then echo "SCROLL_FIND '$label' ketemu (gulir $((i-1))x)"; return 0; fi
    swipe 270 720 270 360
  done
  if has_text "$label"; then echo "SCROLL_FIND '$label' ketemu (gulir 6x)"; return 0; fi
  echo "SCROLL_FIND GAGAL '$label'"; return 1
}
scroll_top() { local i; for i in 1 2 3 4; do swipe 270 360 270 760; done; }
# Isi field berlabel: ketuk, select-all, hapus, ketik.
set_field() {
  local label="$1" value="$2"
  step "set_field $label = $value"
  tap_text "$label" 2
  adb shell input keycombination 113 29; sleep 1
  key 67 1
  type_text "$value"
  sleep 1
}
close_nextstep() {
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    t = m.group(1)
    if t.startswith('Terkabel') or t.startswith('Berikutnya'):
        x2, y1, y2 = int(m.group(4)), int(m.group(3)), int(m.group(5))
        print(x2 - 24, (y1 + y2) // 2); break
PY
)
  if [ -n "$coords" ]; then echo "TUTUP banner langkah -> $coords"; adb shell input tap $coords; else echo "banner langkah tidak ketemu"; fi
  sleep 2
}
tap_device() {
  local name="$1" wait_s="${2:-3}"
  local attempt
  for attempt in atas kanan kiri bawah; do
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="Physical"' /tmp/ui.xml; then echo "TAP_DEVICE '$name' inspector sudah kebuka"; return; fi
    local coords
    coords=$(python3 - "$name" "$attempt" <<'PY'
import re, sys
name, attempt = sys.argv[1], sys.argv[2]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    if m.group(1).strip() == name:
        x1, y1, x2, y2 = map(int, m.groups()[1:])
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        if attempt == 'atas': print(cx, max(y1 - 35, 160))
        elif attempt == 'kanan': print(x2 + 55, cy + 10)
        elif attempt == 'kiri': print(max(x1 - 55, 30), cy + 10)
        else: print(cx, y2 + 55)
        break
PY
)
    if [ -n "$coords" ]; then echo "TAP_DEVICE '$name' $attempt -> $coords"; adb shell input tap $coords; else echo "TAP_DEVICE GAGAL '$name' tidak ketemu"; return; fi
    sleep "$wait_s"
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    if grep -q 'text="Physical"' /tmp/ui.xml; then echo "TAP_DEVICE '$name' OK via $attempt"; return; fi
  done
  echo "TAP_DEVICE '$name' GAGAL semua arah"
}
tap_add_for() {
  local model="$1"
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  local coords
  coords=$(python3 - "$model" <<'PY'
import re, sys
model = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for m in re.finditer(r'text="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', xml):
    nodes.append((m.group(1).strip(), int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5))))
rows = [n for n in nodes if n[0] == model and n[2] > 400]
adds = [n for n in nodes if n[0] == '+ Tambah']
if rows and adds:
    ry = (rows[0][2] + rows[0][4]) // 2
    best = min(adds, key=lambda a: abs((a[2] + a[4]) // 2 - ry))
    print((best[1] + best[3]) // 2, (best[2] + best[4]) // 2)
elif adds:
    a = adds[0]
    print((a[1] + a[3]) // 2, (a[2] + a[4]) // 2)
PY
)
  if [ -n "$coords" ]; then echo "TAP_ADD '$model' -> $coords"; adb shell input tap $coords; else echo "TAP_ADD GAGAL '$model'"; fi
  sleep 3
}
place_model() {
  local query="$1" model="$2" x="$3" y="$4" tag="$5"
  step "taruh $model di $x,$y"
  tap_text "Cari" 3
  tap_text "Cari:" 2
  type_text "$query"
  sleep 2
  shot "$tag-cari-$model"; dump "$tag-cari-$model"
  key 4 2
  tap_add_for "$model"
  shot "$tag-pill-$model"; dump "$tag-pill-$model"
  tap "$x" "$y" 3
  shot "$tag-$model-ditaruh"; dump "$tag-$model-ditaruh"
  sleep 1
}
ensure_cable_mode() {
  if has_text "Kabel Otomatis: ketuk perangkat"; then echo "mode kabel sudah aktif"; return; fi
  step "masuk mode kabel Otomatis"
  tap_text "Perangkat:" 3
  tap_text "Kabel" 3
  shot "kabel-dock"; dump "kabel-dock"
  tap_text "Otomatis" 3
}
# cable_between x1 y1 port1 x2 y2 port2 tag
cable_between() {
  step "kabel $6 ($1,$2 $3) -> ($4,$5 $7)"
  ensure_cable_mode
  tap "$1" "$2" 3
  shot "$6-picker-sumber"; dump "$6-picker-sumber"
  tap_text "$3" 3
  shot "$6-sumber-dipilih"; dump "$6-sumber-dipilih"
  tap "$4" "$5" 3
  shot "$6-picker-tujuan"; dump "$6-picker-tujuan"
  tap_text "$7" 3
  sleep 3
  shot "$6-terkabel"; dump "$6-terkabel"
  close_nextstep
}
open_config() { tap_device "$1" 3; tap_text "Config" 3; }
close_inspector() { key 4 1; tap_text "Tutup" 2; }

echo "== install =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome; dump 01-welcome
step "masuk workspace kosong"
tap_text "Lewati" 3
shot 02-workspace-kosong; dump 02-workspace-kosong

# --- Taruh 9 perangkat satu-satu ---
place_model "2911" "2911" 270 190 "03"
place_model "2960-24TT" "2960-24TT" 270 300 "04"
place_model "Server-DNS-PT" "Server-DNS-PT" 75 435 "05"
place_model "Server-Email-PT" "Server-Email-PT" 195 435 "06"
place_model "Server-DHCP-PT" "Server-DHCP-PT" 315 435 "07"
place_model "Server-Web-PT" "Server-Web-PT" 435 435 "08"
place_model "PC-PT" "PC-PT" 90 575 "09"
place_model "AccessPoint-PT" "AccessPoint-PT" 270 575 "10"
place_model "Smartphone-PT" "Smartphone-PT" 440 575 "11"
shot 12-semua-ditaruh; dump 12-semua-ditaruh

# --- Kabel satu-satu ---
cable_between 270 190 "Gi0/0" 270 300 "Fa0/1" "13-router-switch"
cable_between 270 300 "Fa0/2" 75 435 "Fa0" "14-switch-dns"
cable_between 270 300 "Fa0/3" 195 435 "Fa0" "15-switch-mail"
cable_between 270 300 "Fa0/4" 315 435 "Fa0" "16-switch-dhcp"
cable_between 270 300 "Fa0/5" 435 435 "Fa0" "17-switch-web"
cable_between 270 300 "Fa0/6" 90 575 "Fa0" "18-switch-pc"
cable_between 270 300 "Fa0/7" 270 575 "Port0" "19-switch-ap"
tap_text "Batal" 2
shot 20-semua-terkabel; dump 20-semua-terkabel

# --- Router CLI ---
step "konfig router CLI"
tap_device "Router0" 3
tap_text "CLI" 3
shot 21-router-cli; dump 21-router-cli
tap_text "Ketik perintah" 2
for cmd in "enable" "configure terminal" "interface g0/0" "ip address 192.168.1.1 255.255.255.0" "no shutdown" "end"; do
  step "cli: $cmd"
  type_text "$cmd"
  key 66 2
done
shot 22-router-cli-selesai; dump 22-router-cli-selesai
close_inspector

# --- Server: static IP + service ---
config_server() {
  local name="$1" ip="$2" svc="$3" tag="$4"
  step "konfig $name static $ip + $svc"
  open_config "$name"
  shot "$tag-config-$name"; dump "$tag-config-$name"
  scroll_find "IPv4 Address"
  set_field "IPv4 Address" "$ip"
  key 4 1
  scroll_find "Terapkan IP Interface"
  tap_text "Terapkan IP Interface" 3
  shot "$tag-ip-$name"; dump "$tag-ip-$name"
  scroll_find "Services Server"
  scroll_find "$svc"
  tap_text "$svc" 2
  if [ "$svc" = "DNS Server" ]; then
    scroll_find "Record (domain=IP)"
    set_field "Record (domain=IP)" "netly.local=192.168.1.13"
    key 4 1
  fi
  scroll_find "Simpan Services"
  tap_text "Simpan Services" 3
  shot "$tag-services-$name"; dump "$tag-services-$name"
  close_inspector
}
config_server "Server0" "192.168.1.10" "DNS Server" "23"
config_server "Server1" "192.168.1.11" "Email (SMTP/POP3)" "24"
config_server "Server2" "192.168.1.12" "DHCP Server" "25"
config_server "Server3" "192.168.1.13" "HTTP Server" "26"

# --- PC static ---
step "konfig PC static"
tap_device "PC0" 3
tap_text "Desktop" 3
shot 27-pc-desktop; dump 27-pc-desktop
tap_text "IP Configuration" 3
shot 28-pc-ipconfig; dump 28-pc-ipconfig
set_field "IPv4 Address" "192.168.1.20"
set_field "Default Gateway" "192.168.1.1"
set_field "DNS Server" "192.168.1.10"
key 4 1
scroll_find "Simpan Static"
tap_text "Simpan Static" 3
shot 29-pc-static; dump 29-pc-static
tap_text "Kembali" 2
close_inspector

# --- AP SSID ---
step "konfig AP SSID Netly-WiFi"
open_config "AP0"
shot 30-ap-config; dump 30-ap-config
scroll_find "SSID"
set_field "SSID" "Netly-WiFi"
key 4 1
scroll_find "Simpan Wireless"
tap_text "Simpan Wireless" 3
shot 31-ap-wireless; dump 31-ap-wireless
close_inspector

# --- HP wireless + DHCP ---
step "HP connect wireless + DHCP"
tap_device "Smartphone0" 3
tap_text "Desktop" 3
tap_text "IP Configuration" 3
shot 32-hp-ipconfig; dump 32-hp-ipconfig
scroll_find "Koneksi Wireless"
set_field "SSID tujuan" "Netly-WiFi"
set_field "WPA2 Passphrase" "tkj12345"
key 4 1
scroll_find "Hubungkan Wireless"
tap_text "Hubungkan Wireless" 3
shot 33-hp-wireless; dump 33-hp-wireless
scroll_top
scroll_find "Aktifkan DHCP"
tap_text "Aktifkan DHCP" 4
shot 34-hp-dhcp; dump 34-hp-dhcp
tap_text "Kembali" 2
close_inspector

# --- Finale PC ping + browser ---
step "finale PC ping + browser"
tap_device "PC0" 3
tap_text "Desktop" 3
tap_text "Command Prompt" 3
shot 35-pc-cmd; dump 35-pc-cmd
tap_text "ping 192.168.1.2" 2
type_text "ping 192.168.1.10"
key 66 4
shot 36-pc-ping; dump 36-pc-ping
tap_text "Kembali" 2
tap_text "Web Browser" 3
shot 37-pc-browser; dump 37-pc-browser
tap_text "smk-tkj.sch.id" 2
adb shell input keycombination 113 29; sleep 1
key 67 1
type_text "http://netly.local"
key 4 1
tap_text "Go" 4
shot 38-pc-web; dump 38-pc-web
tap_text "Kembali" 2
close_inspector

step "fit akhir"
tap_text "Pas ke Layar" 3
sleep 3
shot 39-topologi-akhir; dump 39-topologi-akhir
echo "== selesai latihan =="
ls -lh shots/
