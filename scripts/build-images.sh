#!/usr/bin/env bash
# Constrói as imagens dos serviços em paralelo (uma por serviço), com o tempo decorrido a cada 10 s.
# Em caso de erro mostra o fim do log desse serviço. Compatível com o bash 3.2 do macOS (kind).
#
# Uso: build-images.sh <repositório> <tag> serviço...
set -uo pipefail

repo=$1 tag=$2
shift 2
DOCKER=${DOCKER:-docker}
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
start=$SECONDS
pids=()
for svc in "$@"; do
    $DOCKER build -t "$repo/$svc:$tag" "./$svc" >"$logs/$svc.log" 2>&1 &
    pids+=($!)
done
echo "  $(date +%H:%M:%S) building in parallel: $* (tag $tag)"

while :; do
    busy=()
    for i in "${!pids[@]}"; do
        kill -0 "${pids[$i]}" 2>/dev/null && busy+=("${*:i+1:1}")
    done
    [ ${#busy[@]} -gt 0 ] || break
    sleep 1
    t=$((SECONDS - start))
    [ $((t % 10)) -ne 0 ] || echo "    $(date +%H:%M:%S) still building: ${busy[*]} ($t s)"
done

fail=0
for i in "${!pids[@]}"; do
    svc=${*:i+1:1}
    if wait "${pids[$i]}"; then
        echo "  ✓ $svc:$tag"
    else
        echo "✗ Build of $svc failed. Last lines of its log:"
        tail -25 "$logs/$svc.log" | sed 's/^/    /'
        fail=1
    fi
done
[ $fail = 1 ] || echo "  ✓ images built in $((SECONDS - start)) s"
exit $fail
