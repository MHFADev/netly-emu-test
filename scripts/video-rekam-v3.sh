#!/usr/bin/env bash
# REKAM video topologi Netly 2.1.7 v3 (540x960@240) — HYBRID ROBUST.
#
# Kenapa v3: run rekam #53 gagal karena tebakan koordinat ikon
# ("ikon = ketuk +22,+30" salah, reveal-pan menggeser), ketuk
# 48,573 membuka Pengaturan Tampilan, ketuk 434,198 bukan tab
# CLI, lalu kaskade nyasar keluar app. v3 TIDAK menebak:
#  1. Sesudah 9 perangkat ditaruh, dump UI -> parse bounds label
#     tiap perangkat -> koordinat ketuk dari label itu sendiri
#     (seluruh kolom ikon+label DeviceNodeItem bisa diketuk).
#  2. Kabel: parse ulang label SEBELUM tiap kabel (reveal sesudah
#     kabel menggeser pan), gerbang jumlah kabel dari dump yang
#     sama, 1 putaran perbaikan bila belum 7.
#  3. Inspector: ketuk label, dump verifikasi nama perangkat di
#     header + ambil koordinat tab CLI/Config/Desktop dari dump
#     yang sama. Field/tombol semua dump_tap teks persis +
#     scroll_find terbatas. Tutup via content-desc "Tutup".
#  4. ensure_netly sebelum tiap tahap besar: foreground bukan
#     com.netsim.tkj.app -> relaunch + HASIL RECOVERY di log.
#
# Isi dari awal tanpa skip: workspace kosong -> 9 perangkat
# satu-satu -> 7 kabel Otomatis -> CLI router 192.168.1.1 ->
# DNS .10+record netly.local=192.168.1.13 / Mail .11 /
# DHCP .12 pool 192.168.1.0 gw .1 / Web .13 HTTP -> PC static
# .20 gw .1 dns .10 -> AP SSID Netly-WiFi -> HP wireless+DHCP
# -> ping 192.168.1.10 + browser http://netly.local -> Fit.
#
# Layout ketuk kanvas (jarak router-switch 115px, hindari y>560
# pemicu reveal-pan run#50/#53): Router 270,200 Switch 270,315
# server y430 x75/195/315/435, PC/AP/HP y540 x90/270/440.
# Posisi akhir apa pun, koordinat kabel/config dari parse label.
#
# Estimasi durasi rekam: taruh 9x3,2=29 + parse/gate 3 +
# kabel 7x(ketuk2+dump~1,5)=18 + CLI 12 + server 4x13=52 +
# PC 12 + AP 9 + HP 15 + finale 14 + fit 4 = ~168 detik
# (<179 time-limit; dump --compressed biar cepat). Dump
# terencana ~38x. Speed-up post 1,5x -> final ~112 detik.
mkdir -p shots
DUMPS=0
REC_START=0
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
step() { echo "STEP $(date +%s) $1"; }
tap() { echo "TAP $1 $2"; adb shell input tap "$1" "$2"; sleep "${3:-0.45}"; }
type_text() { echo "TEXT $1"; adb shell input text "$(echo "$1" | sed 's/ /%s/g')"; sleep "${2:-0.4}"; }
key() { echo "KEY $1"; adb shell input keyevent "$1"; sleep "${2:-0.5}"; }
swipe_up() { adb shell input swipe 270 720 270 380 450; sleep 0.35; }
clear_field() {
  adb shell input keyevent 123
  adb shell input keyevent 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67 67
  sleep 0.3
}
dump_ui() {
  DUMPS=$((DUMPS+1))
  adb shell uiautomator dump --compressed /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml > /tmp/ui.xml 2>/dev/null
}
# coords_of "teks persis" -> "x y" dari dump terakhir (text dulu,
# lalu content-desc). Kosong bila tidak ada.
coords_of() {
  python3 - "$1" <<'PY'
import re, sys
label = sys.argv[1]
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
nodes = []
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    d = re.search(r'content-desc="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if b:
        nodes.append(((t.group(1) if t else ''), (d.group(1) if d else ''), tuple(map(int, b.groups()))))
for attr in (0, 1):
    for text, desc, (x1, y1, x2, y2) in nodes:
        if (text if attr == 0 else desc).strip() == label:
            print((x1 + x2) // 2, (y1 + y2) // 2); sys.exit()
PY
}
has_text() { grep -qF "$1" /tmp/ui.xml; }
# Ketuk label dari dump TERAKHIR (tanpa dump baru).
tap_from_dump() {
  local label="$1" coords
  coords=$(coords_of "$label")
  if [ -n "$coords" ]; then echo "TAP_LABEL '$label' -> $coords"; adb shell input tap $coords; sleep "${2:-0.55}"; return 0; fi
  echo "TAP_LABEL GAGAL '$label' tidak ada di dump terakhir"; return 1
}
# Dump -> cari label -> ketuk; gulir ke atas maks $2 kali.
tap_label_scroll() {
  local label="$1" max="${2:-4}" i=0 coords
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_of "$label")
    if [ -n "$coords" ]; then
      # Target di bawah lipatan sheet (y>835) belum aman diketuk.
      local cy="${coords#* }"
      if [ "$cy" -le 835 ]; then echo "TAP_LABEL '$label' -> $coords (dump ke-$DUMPS)"; adb shell input tap $coords; sleep 0.6; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "HASIL TAP_LABEL '$label' GAGAL sesudah $max gulir"
  return 1
}
# Gulir sampai label kelihatan TANPA mengetuk (buat menampilkan
# baris HTTP/pool di video tanpa mengubah statusnya).
find_label_scroll() {
  local label="$1" max="${2:-4}" i=0 coords cy
  while [ $i -le $max ]; do
    dump_ui
    coords=$(coords_of "$label")
    if [ -n "$coords" ]; then
      cy="${coords#* }"
      if [ "$cy" -ge 240 ] && [ "$cy" -le 835 ]; then echo "FIND_LABEL '$label' kelihatan di $coords"; sleep 0.7; return 0; fi
    fi
    i=$((i+1)); [ $i -le $max ] && swipe_up
  done
  echo "FIND_LABEL '$label' tidak kelihatan sesudah $max gulir"
  return 1
}
# Isi field berlabel persis (scroll_find + ketuk + kosongkan + ketik).
set_field() {
  local label="$1" value="$2" max="${3:-4}"
  step "set_field $label = $value"
  tap_label_scroll "$label" "$max" || return 1
  clear_field
  type_text "$value" 0.45
  key 4 0.5
}
gate_dump() { # label pola — pakai dump terakhir
  if has_text "$2"; then echo "HASIL $1 LULUS"; else echo "HASIL $1 GAGAL pola '$2' tidak ketemu"; fi
}
ensure_netly() {
  local stage="$1" fg
  fg=$(adb shell dumpsys activity activities 2>/dev/null | grep -m1 -E "topResumedActivity|ResumedActivity")
  case "$fg" in
    *com.netsim.tkj.app*) echo "FOREGROUND OK ($stage)" ;;
    *)
      echo "HASIL RECOVERY foreground bukan Netly di tahap $stage: $fg"
      adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
      sleep 2.5
      ;;
  esac
}
# Parse bounds label 9 perangkat dari dump terakhir -> variabel
# DEV_<nama>="x y" (pusat label). Echo hasil parse ke log.
parse_devices() {
  local out
  out=$(python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
want = ["Router0","Switch0","Server0","Server1","Server2","Server3","PC0","AP0","Smartphone0"]
found = {}
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if t and b and t.group(1).strip() in want and t.group(1).strip() not in found:
        x1, y1, x2, y2 = map(int, b.groups())
        found[t.group(1).strip()] = ((x1 + x2) // 2, (y1 + y2) // 2)
for name in want:
    if name in found:
        print(f'DEV_{name}="{found[name][0]} {found[name][1]}"')
    else:
        print(f'DEV_{name}=""')
PY
)
  echo "PARSE_DEVICES: $(echo "$out" | tr '\n' ' ')"
  eval "$out"
}
cable_count() {
  python3 - <<'PY'
import re
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
m = re.search(r'9 perangkat • (\d+) kabel', xml)
print(m.group(1) if m else -1)
PY
}
# Taruh 1 perangkat pola terbukti run#53: Cari strip -> field ->
# ketik -> tutup keyboard -> + Tambah -> ketuk kanvas.
place() {
  local query="$1" x="$2" y="$3" cari_y="${4:-666}" tambah_y="${5:-510}"
  step "taruh $query di $x,$y"
  tap 404 "$cari_y" 0.55
  tap 270 282 0.4
  type_text "$query" 0.45
  key 4 0.55
  tap 442 "$tambah_y" 0.55
  tap "$x" "$y" 0.65
}
# Buka inspector perangkat $1, verifikasi header, lalu ketuk tab
# $2 dari dump yang sama. Retry kandidat di atas label bila gagal.
open_inspector() {
  local name="$1" tab="$2" attempt coords
  ensure_netly "inspector-$name"
  for attempt in label atas kiri kanan; do
    dump_ui; parse_devices
    local dev_var="DEV_$name"
    coords="${!dev_var}"
    if [ -z "$coords" ]; then echo "HASIL inspector $name GAGAL label tidak terparse"; return 1; fi
    local x="${coords% *}" y="${coords#* }"
    case "$attempt" in
      atas) y=$((y-60)) ;;
      kiri) x=$((x-75)) ;;
      kanan) x=$((x+75)) ;;
    esac
    echo "OPEN $name via $attempt -> $x $y"
    adb shell input tap "$x" "$y"; sleep 0.8
    dump_ui
    if has_text "Physical"; then
      # Header inspector: nama perangkat kiri atas (x<200,y<160),
      # bukan label kanvas di belakang sheet.
      local hdr hy hx
      hdr=$(python3 - "$name" <<'PY'
import re, sys
xml = open('/tmp/ui.xml', encoding='utf-8', errors='ignore').read()
for node in re.findall(r'<node [^>]*>', xml):
    t = re.search(r'text="([^"]*)"', node)
    b = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if t and b and t.group(1).strip() == sys.argv[1]:
        x1, y1, x2, y2 = map(int, b.groups())
        if x1 < 200 and y1 < 160:
            print((x1 + x2) // 2, (y1 + y2) // 2); break
PY
)
      if [ -n "$hdr" ]; then
        echo "HASIL inspector $name LULUS via $attempt"
        tap_from_dump "$tab" 0.7 || return 1
        return 0
      fi
    fi
    echo "OPEN $name via $attempt bukan inspector-nya, tutup+retry"
    tap_from_dump "Tutup" 0.5 || key 4 0.5
  done
  echo "HASIL inspector $name GAGAL semua kandidat"
  return 1
}
close_inspector() {
  dump_ui
  tap_from_dump "Tutup" 0.6 || key 4 0.6
}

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
REC_START=$(date +%s)
sleep 1
step "masuk workspace kosong"
tap 470 111 0.9
shot 02-workspace-kosong

# --- Taruh 9 perangkat satu-satu ---
place "2911" 270 200 420
place "2960-24TT" 270 315
place "Server-DNS-PT" 75 430
place "Server-Email-PT" 195 430
place "Server-DHCP-PT" 315 430
place "Server-Web-PT" 435 430
place "PC-PT" 90 540
place "AccessPoint-PT" 270 540 666 526
place "Smartphone-PT" 440 540
shot 03-semua-ditaruh
dump_ui; parse_devices
gate_dump "taruh-9-perangkat" "9 perangkat"

# --- Kabel Otomatis satu-satu, parse ulang tiap kabel ---
ensure_netly "kabel"
step "masuk mode kabel Otomatis"
tap 171 666 0.6
tap 86 573 0.6
cable_one() { # sumber tujuan label
  dump_ui; parse_devices
  local s_var="DEV_$1" d_var="DEV_$2"
  local s="${!s_var}" d="${!d_var}"
  step "kabel $3 ($1 $s -> $2 $d)"
  if [ -z "$s" ] || [ -z "$d" ]; then echo "HASIL kabel $3 GAGAL koordinat kosong"; return 1; fi
  adb shell input tap $s; sleep 0.55
  adb shell input tap $d; sleep 0.75
}
cable_all() {
  cable_one Router0 Switch0 "Router-Switch"
  cable_one Switch0 Server0 "Switch-DNS"
  cable_one Switch0 Server1 "Switch-Mail"
  cable_one Switch0 Server2 "Switch-DHCP"
  cable_one Switch0 Server3 "Switch-Web"
  cable_one Switch0 PC0 "Switch-PC"
  cable_one Switch0 AP0 "Switch-AP"
}
cable_all
dump_ui
N=$(cable_count)
echo "KABEL terhitung: $N"
if [ "$N" != "7" ]; then
  echo "HASIL kabel-7 putaran-1 GAGAL ($N kabel), putaran perbaikan"
  # Batalkan sumber menggantung bila ada, lalu ulangi semua kabel:
  # connectAuto memilih port bebas berikutnya; pasangan yang sudah
  # tersambung dapat kabel kedua hanya bila port bebas valid ada —
  # server/PC/AP port tunggalnya sudah kepakai jadi ditolak aman,
  # switch-router yang mungkin dobel dicek dari hitungan akhir.
  tap_from_dump "Batal sumber" 0.5 || tap_from_dump "Batal" 0.5 || true
  cable_all
  dump_ui; N=$(cable_count); echo "KABEL sesudah perbaikan: $N"
fi
gate_dump "kabel-7" "7 kabel"
shot 05-semua-terkabel
# Keluar mode kabel: Selesai (fokus sumber) atau X Batal (banner).
tap_from_dump "Selesai" 0.5 || tap_from_dump "Batal" 0.6 || key 4 0.6

# --- Router CLI ---
step "konfig router CLI 192.168.1.1"
if open_inspector Router0 CLI; then
  tap_label_scroll "Ketik perintah…" 1 || tap 270 756 0.5
  for cmd in "enable" "configure terminal" "interface g0/0" "ip address 192.168.1.1 255.255.255.0" "no shutdown" "end"; do
    step "cli: $cmd"
    type_text "$cmd" 0.35
    key 66 0.55
  done
  shot 06-router-cli
  dump_ui; gate_dump "cli-router" "ip address 192.168.1.1"
  key 4 0.5
  close_inspector
else
  echo "HASIL cli-router GAGAL inspector tidak kebuka"
fi

# --- Server: static IP + service ---
config_server() { # nama ip svc-label|http tag
  local name="$1" ip="$2" svc="$3" tag="$4"
  step "konfig $name static $ip + $svc"
  ensure_netly "server-$name"
  open_inspector "$name" Config || { echo "HASIL server-$name GAGAL inspector"; return 1; }
  set_field "IPv4 Address" "$ip" 3
  tap_label_scroll "Terapkan IP Interface" 3
  sleep 0.6
  if [ "$svc" = "http" ]; then
    # HTTP bawaan ON: tampilkan barisnya saja, JANGAN toggle.
    find_label_scroll "HTTP Server" 5 || true
    echo "HTTP ditampilkan, status tetap ON bawaan"
  else
    tap_label_scroll "$svc" 5
    sleep 0.6
    if [ "$svc" = "DNS Server" ]; then
      set_field "Record (domain=IP)" "netly.local=192.168.1.13" 2
    fi
    if [ "$svc" = "DHCP Server" ]; then
      # Pool bawaan 192.168.1.0 / gw 192.168.1.1: tampilkan saja.
      dump_ui; gate_dump "dhcp-pool" "Pool Network"
    fi
  fi
  tap_label_scroll "Simpan Services" 5
  sleep 0.8
  shot "$tag-services-$name"
  dump_ui; gate_dump "server-$name" "Services server tersimpan"
  close_inspector
}
config_server Server0 192.168.1.10 "DNS Server" 07
config_server Server1 192.168.1.11 "Email (SMTP/POP3)" 08
config_server Server2 192.168.1.12 "DHCP Server" 09
config_server Server3 192.168.1.13 http 10

# --- PC static .20 gw .1 dns .10 ---
step "konfig PC static 192.168.1.20"
ensure_netly "pc-static"
if open_inspector PC0 Desktop; then
  tap_label_scroll "IP Configuration" 2
  set_field "IPv4 Address" "192.168.1.20" 2
  set_field "Default Gateway" "192.168.1.1" 2
  set_field "DNS Server" "192.168.1.10" 2
  # Tombol Simpan Static di atas field: gulir balik ke atas.
  adb shell input swipe 270 380 270 720 450; sleep 0.35
  adb shell input swipe 270 380 270 720 450; sleep 0.35
  tap_label_scroll "Simpan Static" 2
  sleep 0.9
  shot 12-pc-static
  dump_ui; gate_dump "pc-static" "Konfigurasi IP static tersimpan"
  tap_from_dump "Kembali" 0.6 || key 4 0.6
  close_inspector
else
  echo "HASIL pc-static GAGAL inspector"
fi

# --- AP SSID Netly-WiFi ---
step "konfig AP SSID Netly-WiFi"
ensure_netly "ap"
if open_inspector AP0 Config; then
  set_field "SSID" "Netly-WiFi" 5
  tap_label_scroll "Simpan Wireless" 3
  sleep 0.9
  shot 14-ap-wireless
  dump_ui; gate_dump "ap-ssid" "Netly-WiFi"
  close_inspector
else
  echo "HASIL ap-ssid GAGAL inspector"
fi

# --- HP connect wireless + DHCP ---
step "HP connect Netly-WiFi + DHCP"
ensure_netly "hp"
if open_inspector Smartphone0 Desktop; then
  tap_label_scroll "IP Configuration" 2
  set_field "SSID tujuan" "Netly-WiFi" 6
  set_field "WPA2 Passphrase" "tkj12345" 2
  tap_label_scroll "Hubungkan Wireless" 2
  sleep 1.4
  shot 16-hp-wireless
  dump_ui; gate_dump "hp-wireless" "Terhubung ke"
  # Aktifkan DHCP di atas: gulir balik ke atas penuh.
  for i in 1 2 3 4; do adb shell input swipe 270 380 270 720 450; sleep 0.3; done
  tap_label_scroll "Aktifkan DHCP" 2
  sleep 1.8
  shot 17-hp-dhcp
  dump_ui; gate_dump "hp-dhcp" "192.168.1."
  tap_from_dump "Kembali" 0.6 || key 4 0.6
  close_inspector
else
  echo "HASIL hp GAGAL inspector"
fi

# --- Finale PC ping + browser ---
step "finale PC ping 192.168.1.10"
ensure_netly "finale"
if open_inspector PC0 Desktop; then
  tap_label_scroll "Command Prompt" 2
  tap_label_scroll "ping 192.168.1.2" 1 || tap 200 507 0.5
  type_text "ping 192.168.1.10" 0.45
  key 66 2.4
  shot 18-pc-ping
  dump_ui; gate_dump "ping" "Reply from 192.168.1.10"
  tap_from_dump "Kembali" 0.6 || key 4 0.6
  step "finale PC browser http://netly.local"
  tap_label_scroll "Web Browser" 2
  # Field URL: teks bawaan apa pun, ketuk field teratas dialog.
  dump_ui
  URLC=$(coords_of "smk-tkj.sch.id")
  if [ -n "$URLC" ]; then adb shell input tap $URLC; sleep 0.5; else tap 200 222 0.5; fi
  clear_field
  type_text "http://netly.local" 0.45
  key 66 2.4
  shot 19-pc-web
  dump_ui; gate_dump "web" "netly"
  tap_from_dump "Kembali" 0.6 || key 4 0.6
  close_inspector
else
  echo "HASIL finale GAGAL inspector PC"
fi

step "Pas ke Layar, tahan topologi utuh"
ensure_netly "fit"
dump_ui
tap_from_dump "Pas ke Layar" 1.0 || tap 117 573 1.0
sleep 2.5
shot 20-topologi-akhir
dump_ui; parse_devices
gate_dump "topologi-akhir" "9 perangkat"
echo "TOTAL DUMP: $DUMPS"
echo "DURASI REKAM: $(( $(date +%s) - REC_START )) detik"

echo "== stop screenrecord =="
adb shell pkill -INT screenrecord
sleep 2
kill $REC_PID 2>/dev/null
adb pull /sdcard/netly-topologi.mp4 shots/netly-topologi.mp4
ls -lh shots/
echo "== selesai rekam v3 =="
