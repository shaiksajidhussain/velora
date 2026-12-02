#!/bin/zsh
# Build environment for this checkout (source it: `source scripts/velora-env.sh`).
#
# BitChordKit pins microsoft/onnxruntime-swift-package-manager 1.24.2 at commit b7fb7f7d. Microsoft has
# removed that repository and download.onnxruntime.ai currently serves a certificate for another host.
# This environment changes no source file:
#  - git fetches the pinned commit from a mirror that holds the identical commit (verified by hash);
#  - the package's own ORT_POD_LOCAL_PATH options point at the two official pod archives, which must
#    match the SHA-256 checksums in that commit's Package.swift (checked by scripts/velora-fetch-ort.sh).
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.https://github.com/Take-Agency/onnxruntime-swift-package-manager.insteadOf"
export GIT_CONFIG_VALUE_0="https://github.com/microsoft/onnxruntime-swift-package-manager"
export ORT_POD_LOCAL_PATH=pod-archive-onnxruntime-c-1.24.2.zip
export ORT_EXTENSIONS_POD_LOCAL_PATH=pod-archive-onnxruntime-extensions-c-0.13.0.zip
