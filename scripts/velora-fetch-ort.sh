#!/bin/zsh
# Copies the two ONNX Runtime pod archives into the resolved package checkout after verifying them
# against the checksums Microsoft published in the pinned Package.swift. Usage:
#   scripts/velora-fetch-ort.sh <DerivedData path>
#   ORT_CHECKOUT=<package checkout> scripts/velora-fetch-ort.sh   (when -clonedSourcePackagesDirPath is used, as in CI)
set -euo pipefail
if [[ -n "${ORT_CHECKOUT:-}" ]]; then
  CHECKOUT="$ORT_CHECKOUT"
else
  DD=${1:?DerivedData path}
  CHECKOUT="$DD/SourcePackages/checkouts/onnxruntime-swift-package-manager"
fi
BASE=https://github.com/NOxygen59/onnxruntime-swift-package-manager/releases/download/binaires-1.24.2
typeset -A SUMS=(
  pod-archive-onnxruntime-c-1.24.2.zip f7100a992d2a8135168c8afd831e6a58b465349101982aa58b3e11d36e600b54
  pod-archive-onnxruntime-extensions-c-0.13.0.zip 346522d1171d4c99cb0908fa8e4e9330a4a6aad39cd83ce36eb654437b33e6b5
)
for f in ${(k)SUMS}; do
  [[ -f "$CHECKOUT/$f" ]] && continue
  curl -sfL -o "$CHECKOUT/$f.part" "$BASE/$f"
  echo "${SUMS[$f]}  $CHECKOUT/$f.part" | shasum -a 256 -c - >/dev/null || { rm -f "$CHECKOUT/$f.part"; echo "checksum mismatch: $f" >&2; exit 1; }
  mv "$CHECKOUT/$f.part" "$CHECKOUT/$f"
done
echo "ONNX Runtime archives verified in $CHECKOUT"
