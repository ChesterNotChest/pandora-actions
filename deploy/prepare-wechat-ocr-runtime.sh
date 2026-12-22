#!/usr/bin/env bash
# Assemble the fixed WeChatOCR-SDK v0.2.1 + official WeChat Linux 4.1.13.29
# unpacked runtime package used by the backend test container and final image.
# Binary inputs and output stay in ignored cache/output paths, never in Git.
set -Eeuo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
OUTPUT=${1:-${WECHAT_OCR_RUNTIME_OUTPUT:-$ROOT/pandora_server/target/wechat-ocr-runtime.tar.gz}}
CACHE_DIR=${WECHAT_OCR_CACHE_DIR:-$ROOT/.cache/wechat-ocr}

SDK_URL=https://github.com/MaaXYZ/WeChatOCR-SDK/releases/download/v0.2.1/WeChatOCR-v0.2.1-linux-x64.tar.gz
SDK_SHA256=18727082efc2953e06c3b3c1ee059039f68c6d822e75bbacb292b509b8a4effc
SDK_ARCHIVE=WeChatOCR-v0.2.1-linux-x64.tar.gz

WECHAT_URL=https://dldir1.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb
WECHAT_SHA256=d5b21c6e21186a58b2c2fd41712a4ef90f9452735931a6b8500e85c5b0913b0b
WECHAT_ARCHIVE=WeChatLinux_x86_64.deb

die() {
    printf 'wechat-ocr-runtime: %s\n' "$*" >&2
    exit 1
}

sha256_of() {
    sha256sum "$1" | awk '{print $1}'
}

fetch_verified() {
    local url=$1 expected=$2 destination=$3 name=$4
    if [[ -f "$destination" ]] && [[ $(sha256_of "$destination") == "$expected" ]]; then
        printf 'using verified cache: %s\n' "$destination"
        return
    fi
    command -v curl >/dev/null 2>&1 || die "curl is required to download $name"
    rm -f -- "$destination" "$destination.part" "$destination.chunk"
    printf 'downloading %s from %s\n' "$name" "$url"
    local attempt=1 size code
    while (( attempt <= 20 )); do
        size=0
        if [[ -f "$destination.part" ]]; then
            size=$(stat -c %s "$destination.part")
        fi
        if (( size > 0 )); then
            code=$(curl -fsSL --connect-timeout 20 --max-time 300 \
                -r "${size}-" -o "$destination.chunk" -w '%{http_code}' "$url" || true)
            if [[ $code == 206 && -s "$destination.chunk" ]]; then
                cat "$destination.chunk" >> "$destination.part"
            fi
        else
            curl -fsSL --connect-timeout 20 --max-time 300 \
                -o "$destination.part" "$url" || true
        fi
        rm -f -- "$destination.chunk"
        if [[ -s "$destination.part" ]] && [[ $(sha256_of "$destination.part") == "$expected" ]]; then
            mv -- "$destination.part" "$destination"
            return
        fi
        attempt=$((attempt + 1))
        sleep 2
    done
    die "failed to download or verify SHA256 for $name"
}

umask 022
mkdir -p "$CACHE_DIR" "$(dirname "$OUTPUT")"

fetch_verified "$SDK_URL" "$SDK_SHA256" "$CACHE_DIR/$SDK_ARCHIVE" "WeChatOCR-SDK v0.2.1"
fetch_verified "$WECHAT_URL" "$WECHAT_SHA256" "$CACHE_DIR/$WECHAT_ARCHIVE" "WeChat Linux 4.1.13.29"

work=$(mktemp -d "${TMPDIR:-/tmp}/wechat-ocr-runtime.XXXXXX")
cleanup() {
    rm -rf -- "$work"
}
trap cleanup EXIT

mkdir -p "$work/sdk"
tar -xzf "$CACHE_DIR/$SDK_ARCHIVE" -C "$work/sdk"
test -f "$work/sdk/bin/wechatocr-worker" || die "SDK worker is missing"
test -f "$work/sdk/lib/libWeChatOCR.so.0.2.1" || die "SDK library is missing"

mkdir -p "$work/root/opt/wechat-ocr-sdk/bin" "$work/root/opt/wechat-ocr-sdk/lib"
install -m 0755 "$work/sdk/bin/wechatocr-worker" "$work/root/opt/wechat-ocr-sdk/bin/wechatocr-worker"
install -m 0755 "$work/sdk/lib/libWeChatOCR.so.0.2.1" "$work/root/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1"
ln -sfn libWeChatOCR.so.0.2.1 "$work/root/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.1"
ln -sfn libWeChatOCR.so.0.2.1 "$work/root/opt/wechat-ocr-sdk/lib/libWeChatOCR.so"

command -v dpkg-deb >/dev/null 2>&1 || die "dpkg-deb is required to unpack WeChat Linux"
mkdir -p "$work/deb"
dpkg-deb -x "$CACHE_DIR/$WECHAT_ARCHIVE" "$work/deb"
test -d "$work/deb/opt/wechat" || die "WeChat runtime tree /opt/wechat is missing"
cp -a "$work/deb/opt/wechat" "$work/root/opt/wechat"

required_files=(
    opt/wechat/wxocr
    opt/wechat/libwxocr.so
    opt/wechat/libmmmojo.so
    opt/wechat/libowl.so
    opt/wechat/ocr_model/text_det_fp16_v2.xnet
    opt/wechat/ocr_model/text_rec_zh13562_fp16_v2.xnet
    opt/wechat-ocr-sdk/bin/wechatocr-worker
    opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1
)
for relative in "${required_files[@]}"; do
    test -s "$work/root/$relative" || die "required runtime file is missing or empty: /$relative"
done
test -x "$work/root/opt/wechat/wxocr" || die "/opt/wechat/wxocr is not executable"
test -x "$work/root/opt/wechat-ocr-sdk/bin/wechatocr-worker" || die "wechatocr-worker is not executable"
test -f "$work/root/opt/wechat/ocr_model/charset_zh13562.txt" \
    || die "ocr_model charset_zh13562.txt is missing"

chmod -R a+rX "$work/root"
chmod a+rx "$work/root/opt/wechat/wxocr" "$work/root/opt/wechat-ocr-sdk/bin/wechatocr-worker"

mkdir -p "$(dirname "$OUTPUT")"
partial="${OUTPUT}.part.$$"
trap 'rm -rf -- "$work"; rm -f -- "$partial"' EXIT
tar -C "$work/root" -czf "$partial" opt/wechat opt/wechat-ocr-sdk
mv -- "$partial" "$OUTPUT"
runtime_sha=$(sha256_of "$OUTPUT")
printf '%s  %s\n' "$runtime_sha" "$(basename "$OUTPUT")" > "${OUTPUT}.sha256"
printf 'runtime_package=%s\nruntime_bytes=%s\nruntime_sha256=%s\n' \
    "$OUTPUT" "$(stat -c %s "$OUTPUT")" "$runtime_sha"
