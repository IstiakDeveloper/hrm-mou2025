#!/bin/bash
# Builds the production Windows app and its installer.
#   source ~/develop/win/env.sh && bash windows/installer/build.sh
# Needs VC_RUNTIME_DIR (folder with vcruntime140.dll) and ISCC (Inno Setup compiler).
# FLUTTER_WINDOWS may name a wrapper script: <wrapper> <app dir> <build arguments>.
set -euo pipefail
cd "$(dirname "$0")/../.."
app=$(pwd -W 2>/dev/null || pwd)
version=$(sed -n 's/^version: *\([0-9.]*\)+.*/\1/p' pubspec.yaml)
defines=(--dart-define=FLAVOR=production --dart-define=APP_VERSION="$version")

if [ -n "${FLUTTER_WINDOWS:-}" ]; then
  bash "$FLUTTER_WINDOWS" "$app" "${defines[@]}"
else
  flutter build windows --release "${defines[@]}"
fi

release=build/windows/x64/runner/Release
# PCs without the Visual C++ runtime need these beside the program.
for dll in vcruntime140.dll vcruntime140_1.dll msvcp140.dll; do cp "$VC_RUNTIME_DIR/$dll" "$release/"; done

mkdir -p build/installer
MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*' "$ISCC" /Qp "/DAppVersion=$version" "/DSourceDir=$app/$release" "/DOutputDir=$app/build/installer" windows/installer/MousumiHRM.iss
ls -l build/installer
