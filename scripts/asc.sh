#!/bin/sh
# 调 App Store Connect API，打印返回的 JSON：scripts/asc.sh <方法> <路径> [JSON]
# 密钥在 ~/.appstoreconnect/notary.env（NOTARY_KEY、NOTARY_KEY_ID、NOTARY_ISSUER），不进仓库。
set -eu
[ $# -ge 2 ] || { echo "用法：$0 <方法> <路径> [JSON]" >&2; exit 2; }
. "$HOME/.appstoreconnect/notary.env"
b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
now=$(date +%s)
head=$(printf '{"alg":"ES256","kid":"%s","typ":"JWT"}' "$NOTARY_KEY_ID" | b64url)
body=$(printf '{"iss":"%s","iat":%d,"exp":%d,"aud":"appstoreconnect-v1"}' "$NOTARY_ISSUER" "$now" $((now + 600)) | b64url)
# openssl 签出来是 DER，JWT 要 r、s 两个 32 字节整数拼在一起。
sig=$(printf %s "$head.$body" | openssl dgst -sha256 -sign "$NOTARY_KEY" | openssl asn1parse -inform DER |
	awk -F: '/INTEGER/ { n = $NF; sub(/^(00)+/, "", n); while (length(n) < 64) n = "0" n; printf "%s", n }' |
	xxd -r -p | b64url)
method=$1 url=https://api.appstoreconnect.apple.com$2
if [ $# -ge 3 ]; then set -- -H 'Content-Type: application/json' -d "$3"; else set --; fi
# 令牌从标准输入给 curl，不出现在进程列表里。
printf 'header = "Authorization: Bearer %s"\n' "$head.$body.$sig" |
	curl -gsS -m 40 --fail-with-body -K - -X "$method" "$@" "$url"
