#!/usr/bin/env bash
# REKAM video topologi Netly 2.1.7 (540x960@240) — tap mentah
# koordinat tetap, TANPA uiautomator dump di jalur utama.
# Dump hanya 6x terencana: gerbang "9 perangkat", gerbang
# "7 kabel", dan 4x ketuk "Simpan Services" (target gulir yang
# posisi persisnya tergantung fling; dump-tap di akhir tahap
# config tiap server, jeda statisnya pendek).
#
# Isi dari awal tanpa skip: workspace kosong -> taruh 9 perangkat
# satu-satu (cari -> + Tambah -> ketuk kanvas) -> 7 kabel Otomatis
# satu-satu -> CLI router -> server DNS/Mail/DHCP/HTTP static IP
# + service -> PC static -> AP SSID Netly-WiFi -> HP wireless +
# DHCP -> PC ping + browser http://netly.local -> Pas ke Layar.
#
# Layout ketuk kanvas (ikon hasil = ketuk +22x,+30y, terverifikasi
# artifact latihan run#50): Router 248,175 Switch 248,252
# DNS 53,334 Mail 173,334 DHCP 293,334 Web 413,334
# PC 68,416 AP 248,416 HP 418,416. Baris terbawah label ~491,
# di atas HUD 545, jadi reveal-pan tidak menggeser kanvas
# (penyebab layout latihan kacau: ketuk y575). Sesudah kabel:
# Batal + ketuk 100% (resetView pan0/zoom1) supaya koordinat
# ikon config = koordinat awal, deterministik.
# Kabel Otomatis = ketuk sumber + ketuk tujuan, port pertama
# bebas yang valid: Gi0/0-Fa0/1, Fa0/2..Fa0/5 ke server Fa0,
# Fa0/6 ke PC Fa0, Fa0/7 ke AP Port0 (urutan kabel di bawah).
#
# Estimasi durasi rekam (jumlah sleep + aksi adb + screencap):
# welcome 2 + taruh 9x3,3=30 + kabel 13 + CLI 9 +
# server 4x11,5=46 + PC 10 + AP 7 + HP 14 + finale 11 +
# gerbang/dump 6x~2=12 + shot tahap ~7
# => ~155-165 detik < batas screenrecord 180 detik
# (time-limit diset 179). Speed-up post-process 1,4-1,6x
# bikin final ~100-115 detik, tetap smooth.
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
step() { echo "STEP $(date +%s) $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-0.5}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep "${2:-0.5}"; }
key() { echo "KEY $1"; adb shell input keyevent "$1"; sleep "${2:-0.6}"; }
# Sapuan lambat (durasi panjang = fling kecil, jarak gulir
# mendekati jarak jari, lebih deterministik daripada swipe 350ms
# di skrip latihan yang fling-nya variabel).
swipe_up() { echo "SWIPE_UP"; adb shell input swipe 270 720 270 360 600; sleep 0.3; }
swipe_up_big() { echo "SWIPE_UP_BIG"; adb shell input swipe 270 750 270 330 600; sleep 0.3; }
swipe_down_big() { echo "SWIPE_DOWN_BIG"; adb shell input swipe 270 330 270 750 600; sleep 0.3; }
# Kosongkan field terisi: ke ujung lalu DEL 35x satu panggilan.
# (Ctrl+A di latihan gagal membersihkan record DNS/SSID.)
clear_field() {
  adb shell input keyevent 123
  adb shell input keyevent 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67
  sleep 0.4
}
DUMPS=0
# Gerbang cek tahap: 1 dump, echo HASIL jelas, lanjut apa pun.
gate() {
  local label="$1" pattern="$2"
  DUMPS=$((DUMPS+1))
  adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
  if grep -q "$pattern" /tmp/ui.xml; then echo "HASIL $label LULUS (dump ke-$DUMPS)"; else echo "HASIL $label GAGAL pola '$pattern' tidak ketemu (dump ke-$DUMPS)"; fi
}
# Ketuk teks persis dari 1 dump (khusus Simpan Services).
# Kalau tombol di luar area aman, sapu sekali + dump ulang
# (tercatat di log; total dump terencana tetap 6 bila mulus).
dump_tap() {
  local label="$1" tries=0 coords
  while [ $tries -lt 3 ]; do
    tries=$((tries+1)); DUMPS=$((DUMPS+1))
    adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
    adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
    coords=$(python3 - "$label" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if t and b and t.group(1).strip() == label:
        x1, y1, x2, y2 = map(int, b.groups())
        cx, cy = (x1 + x2) // 2, (y1 + y2) // 2
        if 250 <= cy <= 830:
            print(cx, cy)
        break
PY
)
    if [ -n "$coords" ]; then
      echo "DUMP_TAP '$label' -> $coords (dump ke-$DUMPS)"
      adb shell input tap $coords; sleep 1.0; return 0
    fi
    echo "DUMP_TAP '$label' di luar area aman, sapu lagi (dump ke-$DUMPS)"
    swipe_up
  done
  echo "HASIL DUMP_TAP '$label' GAGAL sesudah $tries dump"
  return 1
}
# Taruh 1 perangkat: Cari -> field -> ketik -> tutup keyboard ->
# + Tambah -> ketuk kanvas. Koordinat dari XML latihan:
# Cari strip 404,666 (pertama: dock mengembang 404,420),
# field cari 270,282, + Tambah 442,510 (AP 442,526).
place() {
  local query="$1" x="$2" y="$3" cari_y="${4:-666}" tambah_y="${5:-510}"
  step "taruh $query di $x,$y"
  tap 404 "$cari_y" 0.6
  tap 270 282 0.4
  type_text "$query" 0.5
  key 4 0.6
  tap 442 "$tambah_y" 0.6
  tap "$x" "$y" 0.7
}
# Kabel Otomatis: ketuk ikon sumber lalu ikon tujuan.
cable() {
  step "kabel $5"
  tap "$1" "$2" 0.5
  tap "$3" "$4" 0.8
}
close_inspector() { tap 483 117 0.6; }

echo "== install (sebelum rekam) =="
adb install -r netly.apk
adb shell pm clear com.netsim.tkj.app
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome

echo "== mulai screenrecord =="
adb shell rm -f /sdcard/netly-topologi.mp4
adb shell screenrecord --bit-rate 12000000 --time-limit 179 /sdcard/netly-topologi.mp4 &
REC_PID=$!
sleep 1
step "masuk workspace kosong"
tap 470 111 1.0
shot 02-workspace-kosong

# --- Taruh 9 perangkat satu-satu ---
place "2911" 248 175 420
place "2960-24TT" 248 252
place "Server-DNS-PT" 53 334
place "Server-Email-PT" 173 334
place "Server-DHCP-PT" 293 334
place "Server-Web-PT" 413 334
place "PC-PT" 68 416
place "AccessPoint-PT" 248 416 666 526
place "Smartphone-PT" 418 416
shot 03-semua-ditaruh
gate "taruh-9-perangkat" "9 perangkat"

# --- Kabel Otomatis satu-satu ---
# Buka dock (strip 171,666) -> chip Kabel 86,573 langsung
# memilih Otomatis + dock melipat lagi (source selectCableType).
step "masuk mode kabel Otomatis"
tap 171 666 0.7
tap 86 573 0.7
cable 270 200 270 282 "Router Gi0/0 - Switch Fa0/1"
cable 270 282 75 364 "Switch Fa0/2 - DNS Fa0"
cable 270 282 195 364 "Switch Fa0/3 - Mail Fa0"
cable 270 282 315 364 "Switch Fa0/4 - DHCP Fa0"
cable 270 282 435 364 "Switch Fa0/5 - Web Fa0"
cable 270 282 90 446 "Switch Fa0/6 - PC Fa0"
cable 270 282 270 446 "Switch Fa0/7 - AP Port0"
step "keluar mode kabel + reset tampilan 100%"
tap 329 210 0.6
tap 48 573 0.7
shot 05-semua-terkabel
gate "kabel-7" "7 kabel"

# --- Router CLI ---
step "konfig router CLI 192.168.1.1"
tap 270 200 0.7
tap 434 198 0.6
tap 270 756 0.5
for cmd in "enable" "configure terminal" "interface g0/0" "ip address 192.168.1.1 255.255.255.0" "no shutdown" "end"; do
  step "cli: $cmd"
  type_text "$cmd" 0.4
  key 66 0.6
done
shot 06-router-cli
key 4 0.6
close_inspector

# --- Server: static IP + service ---
# Config: field IPv4 270,642 -> ketik -> tutup keyboard ->
# Terapkan 270,587 (terbukti latihan Server0/1). Lalu 1 sapuan
# lambat: baris DHCP ~572, DNS ~675, HTTP ~778.
config_server() {
  local name="$1" ix="$2" ip="$3" svc="$4" tag="$5"
  step "konfig $name static $ip + $svc"
  tap "$ix" 364 0.7
  tap 270 198 0.6
  tap 270 642 0.5
  type_text "$ip" 0.5
  key 4 0.6
  tap 270 587 0.8
  swipe_up
  case "$svc" in
    dns)
      tap 270 675 0.8
      tap 270 774 0.6
      clear_field
      type_text "netly.local=192.168.1.13" 0.6
      key 4 0.6
      swipe_up; swipe_up; swipe_up
      ;;
    email)
      swipe_up
      tap 270 737 0.8
      swipe_up; swipe_up; swipe_up
      ;;
    dhcp)
      tap 270 572 0.9
      swipe_up; swipe_up; swipe_up; swipe_up
      ;;
    http)
      # HTTP bawaan sudah ON (default httpEnabled=true):
      # jangan di-toggle (malah mati), tampilkan lalu simpan.
      sleep 1.0
      swipe_up; swipe_up; swipe_up; swipe_up
      ;;
  esac
  dump_tap "Simpan Services"
  shot "$tag-services-$name"
  close_inspector
}
config_server "Server0" 75 "192.168.1.10" dns "07"
config_server "Server1" 195 "192.168.1.11" email "08"
config_server "Server2" 315 "192.168.1.12" dhcp "09"
config_server "Server3" 435 "192.168.1.13" http "10"

# --- PC static .20 gw .1 dns .10 ---
# Desktop 434,198 -> IP Configuration 156,294. Dialog:
# tombol Aktifkan DHCP ~140,279 / Simpan Static ~400,279,
# field IPv4 ~270,369 Gateway ~270,567 DNS ~270,666.
step "konfig PC static 192.168.1.20"
tap 90 446 0.9
tap 434 198 0.8
tap 156 294 0.9
tap 270 369 0.6
type_text "192.168.1.20" 0.6
key 4 0.6
tap 270 567 0.6
type_text "192.168.1.1" 0.6
key 4 0.6
tap 270 666 0.6
type_text "192.168.1.10" 0.6
key 4 0.6
swipe_down_big; swipe_down_big
tap 400 279 1.2
shot 12-pc-static
tap 69 132 0.8
close_inspector

# --- AP SSID Netly-WiFi ---
# Config AP tab 393,198. 2 sapuan besar: SSID field ~270,267,
# Simpan Wireless ~270,456 (dari bounds AP di latihan
# 25-services-Server2 digeser 2 sapuan).
step "konfig AP SSID Netly-WiFi"
tap 270 446 0.9
tap 393 198 0.8
swipe_up_big; swipe_up_big
tap 270 267 0.6
clear_field
type_text "Netly-WiFi" 0.6
key 4 0.6
tap 270 456 1.2
shot 14-ap-wireless
close_inspector

# --- HP connect wireless + DHCP ---
# IP Configuration, 3 sapuan besar ke Koneksi Wireless:
# SSID tujuan ~270,573, WPA2 ~270,672, Hubungkan ~270,771.
step "HP connect Netly-WiFi + DHCP"
tap 440 446 0.9
tap 434 198 0.8
tap 156 294 0.9
swipe_up_big; swipe_up_big; swipe_up_big
tap 270 573 0.6
type_text "Netly-WiFi" 0.6
key 4 0.6
tap 270 672 0.6
type_text "tkj12345" 0.6
key 4 0.6
tap 270 771 1.6
shot 16-hp-wireless
swipe_down_big; swipe_down_big; swipe_down_big
tap 140 279 2.0
shot 17-hp-dhcp
tap 69 132 0.8
close_inspector

# --- Finale PC ping + browser ---
step "finale PC ping 192.168.1.10"
tap 90 446 0.9
tap 434 198 0.8
tap 418 294 0.9
tap 200 507 0.6
type_text "ping 192.168.1.10" 0.6
key 66 2.6
shot 18-pc-ping
tap 69 132 0.8
step "finale PC browser http://netly.local"
tap 396 390 0.9
tap 200 222 0.6
clear_field
type_text "http://netly.local" 0.6
key 66 2.6
shot 19-pc-web
tap 69 132 0.8
close_inspector

step "Pas ke Layar, tahan topologi utuh"
tap 117 573 2.5
shot 20-topologi-akhir
echo "TOTAL DUMP: $DUMPS (terencana 6)"

echo "== stop screenrecord =="
adb shell pkill -INT screenrecord
sleep 2
kill $REC_PID 2>/dev/null
adb pull /sdcard/netly-topologi.mp4 shots/netly-topologi.mp4
ls -lh shots/
echo "== selesai rekam =="
