#!/bin/bash
# Test 2.7.3: panel depan MikroTik (Physical) + dialog aksesori/Kerapian.
# MANUAL tanpa import .npt. Semua cek non-fatal: gagal satu langkah, lanjut.
# Helper mengikuti pola scripts/test-272.sh.
mkdir -p shots
tap(){ adb shell input tap $1 $2; }
swipe(){ adb shell input swipe $1 $2 $3 $4 ${5:-300}; }
shot(){ adb exec-out screencap -p > "shots/$1.png"; echo "shot $1"; }
dump(){ adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1; adb pull /sdcard/ui.xml /tmp/ui.xml >/dev/null 2>&1; }
# tap_text <teks>: ketuk elemen yang text/content-desc-nya memuat teks itu.
# Return 1 (tanpa berhenti) kalau tidak ketemu.
tap_text(){
  dump
  local B=$(grep -o "text=\"[^\"]*$1[^\"]*\"[^>]*" /tmp/ui.xml | head -1 | grep -o 'bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"')
  if [ -z "$B" ]; then
    B=$(grep -o "content-desc=\"[^\"]*$1[^\"]*\"[^>]*" /tmp/ui.xml | head -1 | grep -o 'bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"')
  fi
  if [ -z "$B" ]; then echo "tap_text GAGAL: '$1' tidak ditemukan"; return 1; fi
  local N=($(echo "$B" | grep -o '[0-9]*'))
  local X=$(( (N[0]+N[2])/2 )) Y=$(( (N[1]+N[3])/2 ))
  echo "tap_text '$1' -> $X $Y"
  tap $X $Y
  return 0
}
# cek <label> <teks>: satu baris HASIL OK/GAGAL dari dump UI saat ini.
cek(){
  dump
  if grep -Fq "$2" /tmp/ui.xml; then echo "HASIL OK: $1 memuat '$2'"; else echo "HASIL GAGAL: $1 tidak memuat '$2'"; fi
}
# cek_scroll <shot> <label> <teks...>: dump+screenshot, scroll sheet ke bawah
# sampai semua teks ketemu (maks 4 layar), lalu HASIL per teks.
cek_scroll(){
  local SHOT="$1" LABEL="$2"; shift 2
  : > /tmp/all.xml
  local I=0 OK N
  while [ $I -lt 4 ]; do
    dump; cat /tmp/ui.xml >> /tmp/all.xml; shot "$SHOT"
    OK=1
    for N in "$@"; do grep -Fq "$N" /tmp/all.xml || OK=0; done
    [ "$OK" = 1 ] && break
    swipe 540 1850 540 950 400; sleep 1; I=$((I+1))
  done
  for N in "$@"; do
    if grep -Fq "$N" /tmp/all.xml; then echo "HASIL OK: $LABEL memuat '$N'"; else echo "HASIL GAGAL: $LABEL tidak memuat '$N'"; fi
  done
}
# place <query> <x> <y>: pola test-272 (palette -> cari -> ketuk hasil -> ketuk canvas).
place(){
  tap 1010 2200; sleep 2
  tap 540 330; sleep 1
  adb shell input text "$1"; sleep 2; dump
  local B=$(grep -o 'bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"' /tmp/ui.xml | sed -n '6p')
  local N=($(echo "$B" | grep -o '[0-9]*'))
  if [ ${#N[@]} -ge 4 ]; then tap $(( (N[0]+N[2])/2 )) $(( (N[1]+N[3])/2 )); else tap 540 700; fi
  sleep 1; tap $2 $3; sleep 2
  echo "placed $1 di $2 $3"
}
# buka_physical <x> <y> <nama>: ketuk perangkat -> inspector -> tab Physical.
buka_physical(){
  tap $1 $2; sleep 2; dump; shot "09-inspector-$3"
  if tap_text "Physical"; then sleep 2
  elif tap_text "Fisik"; then sleep 2
  else echo "HASIL GAGAL: tab Physical $3 tidak ditemukan"; fi
}
tutup(){
  if tap_text "Tutup"; then sleep 2; else adb shell input keyevent 4; sleep 2; fi
}

echo "=== mulai test 2.7.3 ==="
shot 01-awal

# a. Taruh RB750Gr3 (hEX) + PC-PT, kabeli Otomatis (pola test-272).
place RB750 500 400
place PC-PT 360 400
shot 02-dua-perangkat
tap_text "Otomatis"; sleep 1; tap 500 400; sleep 2
shot 03-kabel-otomatis
echo "HASIL INFO: kabel Otomatis PC-PT ke RB750Gr3 dicoba (cek visual 03)"

# b. Panel depan hEX: Panel depan + microSD + ether1.
buka_physical 500 400 hex
cek_scroll 10-panel-hex "panel RB750Gr3" "Panel depan" "microSD" "ether1"
tutup; shot 10b-canvas-setelah-hex

# c. Panel depan hAP lite: Panel depan + power.
place RB941 650 400
shot 11a-haplite-terpasang
buka_physical 650 400 haplite
cek_scroll 11-panel-haplite "panel RB941-2nD" "Panel depan" "power"
tutup

# d. Panel depan RB4011: SFP+.
place RB4011 800 400
shot 12a-rb4011-terpasang
buka_physical 800 400 rb4011
cek_scroll 12-panel-rb4011 "panel RB4011iGS+RM" "Panel depan" "SFP+"
tutup; shot 12b-canvas-semua

# e. Aksesori Cable Ties di rute kabel PC(360,400)-RB750(500,400), tengah 430,400.
tap 430 400; sleep 2; dump; shot 13a-kabel-pc-rb750
if tap_text "Aksesori Kabel"; then sleep 2
elif tap_text "Aksesori"; then sleep 2
else echo "HASIL GAGAL: chip Aksesori Kabel tidak ditemukan"; fi
dump; shot 13b-chip-aksesori
if tap_text "Cable Ties"; then sleep 2; else echo "HASIL GAGAL: pilihan Cable Ties tidak ditemukan"; fi
dump; shot 13c-mode-cable-ties
# Pasang di rute kabel (kalau mode penempatan), lalu keluar lewat pill Selesai.
tap 430 400; sleep 2; dump; shot 13d-cable-ties-terpasang
if tap_text "Selesai"; then sleep 2; else echo "HASIL INFO: pill Selesai tidak ditemukan, pakai Back"; adb shell input keyevent 4; sleep 2; fi
shot 13e-setelah-selesai
# Ketuk aksesori di tengah rute -> dialog info aksesori.
tap 430 400; sleep 2; shot 13-dialog-aksesori
cek "dialog aksesori" "Cable Ties"
tutup
# Ketuk kabel (geser dari ikon aksesori) -> dialog kabel, cek baris Kerapian.
tap 410 400; sleep 2; dump; shot 14-dialog-kabel-kerapian
if ! grep -Fq "Kerapian" /tmp/ui.xml; then
  adb shell input keyevent 4; sleep 1
  tap 460 400; sleep 2; dump; shot 14-dialog-kabel-kerapian
fi
cek "dialog kabel" "Kerapian"
tutup

shot 15-akhir
echo "=== selesai test 2.7.3 ==="
ls -la shots/
