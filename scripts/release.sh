#!/bin/bash
# Puts files on this run's release, which the jobs share.
set -euo pipefail
gh release view "$TAG" >/dev/null 2>&1 || gh release create "$TAG" --prerelease --title "Build ${GITHUB_RUN_NUMBER}" --notes "GenMagic for iPhone, build ${GITHUB_RUN_NUMBER}: the unsigned app and pictures of its screens." || true
sleep 3
gh release upload "$TAG" "$@" --clobber
