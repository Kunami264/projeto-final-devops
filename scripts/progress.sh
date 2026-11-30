#!/usr/bin/env bash
# Corre um comando demorado, mostra-o e, a cada 10 s, o tempo decorrido, o limite e os pods por arrancar.
# Uso: progress.sh <namespace ou -> <limite, texto> comando [argumentos...]
set -uo pipefail
ns=$1 limit=$2
shift 2
echo "  comando: $*"
"$@" &
pid=$!
trap 'kill $pid 2>/dev/null; exit 130' INT TERM
start=$SECONDS last=0
while kill -0 $pid 2>/dev/null; do
    sleep 1
    t=$((SECONDS - start))
    [ $((t - last)) -ge 10 ] || continue
    last=$t
    pods=""
    if [ "$ns" != - ]; then
        pods=$(${KUBECTL:-kubectl} get pods -n "$ns" --no-headers --request-timeout=5s 2>/dev/null </dev/null |
            awk '{split($2, r, "/"); if (r[1] != r[2] && $3 != "Completed") printf " %s=%s", $1, $3}')
    fi
    kill -0 $pid 2>/dev/null && echo "    a aguardar ($t s de no máximo $limit)${pods:+ · por concluir:$pods}"
done
wait $pid
