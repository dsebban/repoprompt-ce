#!/usr/bin/env bash
# QA only: build the rpce-blood search engine that this branch ships inside the app.
# Usage: build_blood_engine.sh <output>
set -euo pipefail

OUTPUT="${1:?usage: $0 <output>}"
ENGINE_TAG="v0.9.0"
ENGINE_COMMIT="5f5a03077730d3162ad6e9e71960ea976766b669"
BLOOD_VERSION="0.0.24"
BLOOD_SHA256="092cfc0b1a1b47b59e237d0ccf419a0c39ccc57e2f88b348fea947490574fac7"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir "$work/toolchain" "$work/home"

curl -fsSL --proto '=https' --tlsv1.2 --retry 3 -o "$work/blood.tar.gz" \
    "https://github.com/anomalyco/blood/releases/download/v$BLOOD_VERSION/blood-$BLOOD_VERSION-macos-arm64.tar.gz"
echo "$BLOOD_SHA256  $work/blood.tar.gz" | shasum -a 256 -c - >/dev/null
tar -xzf "$work/blood.tar.gz" -C "$work/toolchain"

git clone -q --depth 1 --branch "$ENGINE_TAG" https://github.com/dsebban/rpce-blood.git "$work/source"
[[ "$(git -C "$work/source" rev-parse HEAD)" == "$ENGINE_COMMIT" ]] ||
    { echo "ERROR: rpce-blood $ENGINE_TAG is not at $ENGINE_COMMIT" >&2; exit 1; }

cd "$work/source"
# The packaging step holds signing secrets; the compiler and its packages get none of them.
blood() {
    env -i PATH=/usr/bin:/bin HOME="$work/home" TMPDIR="${TMPDIR:-/tmp}" BLOOD_TOOLCHAIN=local \
        "$work/toolchain/blood" "$@"
}
blood pkg fetch
blood build rp_cli.main --lto full --opt 3 -o "$OUTPUT"
