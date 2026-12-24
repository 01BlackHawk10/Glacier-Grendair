#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.5.2-stable"
GODOT_TEMPLATE_DIR="4.5.2.stable"
CACHE_DIR=".godot-build"
BIN_PATH="${CACHE_DIR}/Godot_v${GODOT_VERSION}_linux.x86_64"
TEMPLATE_DEST="${HOME}/.local/share/godot/export_templates/${GODOT_TEMPLATE_DIR}"

mkdir -p "${CACHE_DIR}" "${TEMPLATE_DEST}" build/web

extract_zip() {
  local archive="$1"
  local dest="$2"
  shift 2
  if command -v unzip >/dev/null 2>&1; then
    if [ "$#" -gt 0 ]; then
      unzip -oq "${archive}" "$@" -d "${dest}"
    else
      unzip -oq "${archive}" -d "${dest}"
    fi
  else
    python3 - "${archive}" "${dest}" "$@" <<'PY'
import fnmatch, os, sys, zipfile
archive, dest = sys.argv[1], sys.argv[2]
patterns = sys.argv[3:]
with zipfile.ZipFile(archive, "r") as zf:
    for name in zf.namelist():
        if not patterns or any(fnmatch.fnmatch(name, p) for p in patterns):
            zf.extract(name, dest)
PY
  fi
}

if [ ! -f "${BIN_PATH}" ]; then
  echo "Downloading Godot ${GODOT_VERSION}..."
  curl -fsSL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -o "${CACHE_DIR}/godot.zip"
  extract_zip "${CACHE_DIR}/godot.zip" "${CACHE_DIR}"
  chmod +x "${BIN_PATH}"
  rm -f "${CACHE_DIR}/godot.zip"
fi

if [ ! -f "${TEMPLATE_DEST}/web_nothreads_release.zip" ]; then
  echo "Downloading Godot ${GODOT_VERSION} Web export templates..."
  curl -fsSL "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz" -o "${CACHE_DIR}/templates.tpz"
  mkdir -p "${CACHE_DIR}/templates"
  extract_zip "${CACHE_DIR}/templates.tpz" "${CACHE_DIR}/templates" "templates/web_*" "templates/version.txt"
  mv "${CACHE_DIR}/templates/templates/"* "${TEMPLATE_DEST}/"
  rm -rf "${CACHE_DIR}/templates" "${CACHE_DIR}/templates.tpz"
fi

echo "Exporting Glacier Grenadier to build/web/index.html..."
"${BIN_PATH}" --headless --path . --export-release "Web" build/web/index.html
cp -f assets/icons/favicon.svg build/web/favicon.svg
echo "Web export complete."
