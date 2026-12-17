#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "$(uname -s)" != Darwin ]] || ! command -v xcodebuild >/dev/null; then
    echo '请在已安装 Xcode 的 Mac 上执行。' >&2
    exit 1
fi
xcodebuild -version
xcrun --sdk appletvsimulator --show-sdk-version
xcrun --sdk appletvos --show-sdk-version
work=$(mktemp -d "${TMPDIR:-/tmp}/MyDouyinATV.XXXXXXXX")
trap 'rm -rf "$work"' EXIT

check() {
    local name="$1"
    shift
    xcrun --sdk macosx swiftc -swift-version 5 "$@" "Tests/$name.swift" -o "$work/$name"
    "$work/$name"
}

src=MyDouyinATV/Features
check DouyinChecks "$src/Douyin/"{DouyinPage,DouyinClient,DouyinTrends}.swift
check HongguoChecks "$src/Hongguo/"{HongguoClient,HongguoProgress}.swift
check VODChecks MyDouyinATV/Core/Models/VOD.swift "$src/TVBox/"{TVBoxClient,BoxXML}.swift

build() {
    xcodebuild -project MyDouyinATV.xcodeproj -scheme MyDouyinATV \
        -configuration "$1" -destination "generic/platform=$2" \
        -derivedDataPath "$work/$1" CODE_SIGNING_ALLOWED=NO build
}
build Debug 'tvOS Simulator'
build Release tvOS
echo '三组离线检查与两次免签名构建通过。仍需签名安装并验证真机播放。'
