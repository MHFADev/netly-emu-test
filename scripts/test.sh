#!/usr/bin/env bash
# Tes manual Netly via adb: install, launch, screenshot welcome + workspace.
# Koordinat untuk layar 540x960@240. Sesuaikan per batch.
set -u
mkdir -p shots
shot() { adb exec-out screencap -p > "shots/$1.png"; echo "SHOT $1"; }
tap() { adb shell input tap "$1" "$2"; sleep "${3:-2}"; }

echo "== install =="
adb install -r netly.apk
adb shell dumpsys package com.netsim.tkj.app | grep -E "versionName|versionCode" | head -2

echo "== launch =="
adb shell monkey -p com.netsim.tkj.app -c android.intent.category.LAUNCHER 1
sleep 8
shot 01-welcome

# Masuk workspace: tombol mulai/masuk di welcome (kira-kira tengah bawah).
# Kalau welcome sudah di-skip, tap ini jatuh di kanvas kosong, tidak merusak.
tap 270 820 4
shot 02-workspace

echo "== selesai =="
ls -lh shots/
