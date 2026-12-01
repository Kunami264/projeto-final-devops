#!/usr/bin/env bash
# Prepara e limpa o MicroK8s só com as permissões do grupo microk8s: nada aqui precisa de root.
#
#   - os addons são os manifestos que vêm com o MicroK8s, aplicados com kubectl;
#   - as imagens são carregadas pelo socket do containerd, que o grupo microk8s pode usar.
# Ligar e parar o MicroK8s é pedido ao serviço instalado uma única vez na preparação da máquina
# (instalar-servico-microk8s.sh), através de um socket que só o grupo do MicroK8s pode usar.
#
# Uso: microk8s.sh up | stop | service-ok | addons | ingress | remove-addons | wipe | load IMAGEM... | images | rmi IMAGEM
#      | prune | dns-fallback
set -euo pipefail

KUBECTL=${KUBECTL:-microk8s kubectl}
DOCKER=${DOCKER:-docker}
SNAP=/snap/microk8s/current
DATA=/var/snap/microk8s/current
COMMON=/var/snap/microk8s/common
ADDONS=$COMMON/addons/core/addons
KUBELET_ARGS=$DATA/args/kubelet
SYS=kube-system

# Com limite: com o MicroK8s meio arrancado, o kubectl pode ficar pendurado para sempre
k() { timeout "${K_TIMEOUT:-150}" $KUBECTL "$@"; }
ctr() {
    "$SNAP/bin/ctr" --address "$COMMON/run/containerd.sock" --namespace k8s.io "$@"
}
die() { echo "✗ $*" >&2; exit 1; }

# wait_for <descrição> <limite em s> <comando de teste...>: mostra o tempo decorrido a cada 10 s
wait_for() {
    local what=$1 limit=$2 start=$SECONDS last=0 t
    shift 2
    until "$@" >/dev/null 2>&1; do
        t=$((SECONDS - start))
        [ "$t" -lt "$limit" ] || { diagnose; die "$what não ficou pronto em $limit s"; }
        if [ $((t - last)) -ge 10 ]; then
            last=$t
            echo "    a aguardar: $what ($t s de no máximo $limit s)"
        fi
        sleep 2
    done
    echo "  ✓ $what ($((SECONDS - start)) s)"
}

diagnose() {
    echo "----- diagnóstico -----"
    k get nodes -o wide --request-timeout=10s || true
    k get pods -n $SYS -o wide --request-timeout=10s || true
    k get events --request-timeout=10s -n $SYS --sort-by=.lastTimestamp 2>/dev/null | tail -15 || true
}

# ── Arranque ─────────────────────────────────────────────────────────
unit_up() { systemctl is-active --quiet "snap.microk8s.daemon-$1"; }
services_up() { unit_up containerd && unit_up kubelite && { unit_up k8s-dqlite || unit_up etcd; }; }

lease_age() { # segundos desde o último sinal de vida do nó (o kubelet renova-o a cada 10 s)
    local t
    t=$(K_TIMEOUT=10 k get leases -n kube-node-lease --request-timeout=8s \
        -o jsonpath='{.items[0].spec.renewTime}' 2>/dev/null) && [ -n "$t" ] || return 1
    echo $(($(date +%s) - $(date -d "$t" +%s)))
}

running() {
    # A API pode responder de cache com a base de dados parada, e "microk8s status" devolve sucesso mesmo
    # parado: confirmam-se os serviços do sistema e o sinal de vida do nó
    local age
    [ ! -e $DATA/var/lock/stopped.lock ] && services_up || return 1
    K_TIMEOUT=8 k get --raw=/readyz --request-timeout=5s >/dev/null 2>&1 || return 1
    age=$(lease_age) && [ "$age" -lt 60 ]
}

wait_running() { # <limite em s>: 1 se não responder a tempo, com progresso
    local start=$SECONDS t
    until running; do
        t=$((SECONDS - start))
        [ "$t" -lt "$1" ] || return 1
        echo "    a aguardar: MicroK8s a responder ($t s de no máximo $1 s)"
        sleep 5
    done
}

SERVICE_SOCKET=/run/projeto-final-microk8s.sock

service_ok() { [ -w $SERVICE_SOCKET ] && systemctl is-active --quiet projeto-final-microk8s.socket; }

service() { # start | stop: pede ao serviço e mostra o progresso
    local tmp pid start=$SECONDS
    tmp=$(mktemp)
    python3 - "$SERVICE_SOCKET" "$1" >"$tmp" 2>&1 <<'PY' &
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(420)
s.connect(sys.argv[1])
s.sendall((sys.argv[2] + "\n").encode())
print(s.makefile().read().strip() or "erro: sem resposta do serviço")
PY
    pid=$!
    while kill -0 $pid 2>/dev/null; do
        sleep 1
        t=$((SECONDS - start))
        [ $((t % 10)) -ne 0 ] || [ $t = 0 ] || echo "    a aguardar o MicroK8s ($t s de no máximo 420 s)"
    done
    wait $pid || true
    if [ "$(cat "$tmp")" = ok ]; then rm -f "$tmp"; return 0; fi
    echo "✗ O serviço respondeu: $(tail -1 "$tmp")" >&2
    rm -f "$tmp"
    return 1
}

need_service() {
    service_ok && return
    echo "✗ $1, e falta o passo de preparação da máquina que permite ao make ligá-lo e pará-lo."
    echo "  Faz-se uma única vez, pelo administrador, na pasta do projeto: scripts/instalar-servico-microk8s.sh"
    die "Instruções no README, secção 3.5. Depois, repetir o comando make."
}

up() {
    [ -d $SNAP ] || die "O MicroK8s não está instalado (README, secção 3.4)"
    [ -r $DATA/args/kubelet ] || die "O utilizador $(id -un) não está no grupo microk8s (README, secção 3.3). Depois de o adicionar, iniciar nova sessão."
    if running; then return; fi
    # Com os processos a correr pode estar só a acabar de arrancar: espera-se antes de o reiniciar
    if [ ! -e $DATA/var/lock/stopped.lock ] && pgrep -x kubelite >/dev/null; then
        if services_up && wait_running 90; then echo "  ✓ MicroK8s a responder"; return; fi
        need_service "O MicroK8s está a correr mas não responde"
        echo "===== [K8S] O MicroK8s não responde: a reiniciar ====="
        service stop || die "Não foi possível parar o MicroK8s"
    else
        need_service "O MicroK8s está parado"
        echo "===== [K8S] MicroK8s parado: a ligar (1-2 min) ====="
    fi
    service start || die "Não foi possível ligar o MicroK8s (journalctl -u 'projeto-final-microk8s@*')"
    wait_running 300 || { diagnose; die "O MicroK8s não respondeu em 300 s"; }
    echo "  ✓ MicroK8s a responder"
}

stop_cluster() {
    if [ -e $DATA/var/lock/stopped.lock ] || { ! running && ! pgrep -x kubelite >/dev/null; }; then
        echo "  o MicroK8s já está parado"
        return
    fi
    need_service "O MicroK8s está a correr"
    echo "===== [K8S] A parar o MicroK8s (até 1 min; os dados mantêm-se) ====="
    service stop || die "Não foi possível parar o MicroK8s"
    echo "  ✓ MicroK8s parado. Volta a ligar-se com make run-stg / run-prd, ou quando a máquina reiniciar"
}

# ── Addons (manifestos do MicroK8s, sem "microk8s enable") ───────────
nameservers() {
    # Com --resolv-conf no kubelet, o CoreDNS herda os servidores DNS da máquina. Sem ele, indicam-se
    # diretamente: o /etc/resolv.conf do Ubuntu aponta para 127.0.0.53 e o CoreDNS entrava em ciclo.
    if grep -q -- '^--resolv-conf' $KUBELET_ARGS; then echo /etc/resolv.conf; return; fi
    local ns
    ns=$(awk '$1 == "nameserver" && $2 ~ /^[0-9.]+$/ && $2 !~ /^127\./ {print $2}' \
        /run/systemd/resolve/resolv.conf /etc/resolv.conf 2>/dev/null | sort -u | head -3 | tr '\n' ' ')
    echo "${ns:-8.8.8.8 8.8.4.4}"
}

manifest() {
    local out
    out=$(render "$1") || return 1
    if grep -qE '\$[A-Z_]{3,}' <<<"$out"; then
        die "O manifesto '$1' desta versão do MicroK8s tem variáveis desconhecidas: $(grep -oE '\$[A-Z_]{3,}' <<<"$out" | sort -u | tr '\n' ' ')"
    fi
    echo "$out"
}

render() {
    local arch
    case $1 in
        dns) sed -e 's|\$ALLOWESCALATION|false|g' -e "s|\\\$NAMESERVERS|$(nameservers)|g" \
            -e 's|\$DNSIP|10.152.183.10|g' -e 's|\$CLUSTERDOMAIN|cluster.local|g' $ADDONS/dns/coredns.yaml ;;
        storage) sed -e "s|\\\$SNAP_COMMON|$COMMON|g" -e 's|\$RECLAIM_POLICY|Delete|g' \
            -e 's|\$DEFAULT_CLASS|true|g' $ADDONS/hostpath-storage/storage.yaml ;;
        metrics)
            case $(uname -m) in aarch64 | arm64) arch=arm64 ;; *) arch=amd64 ;; esac
            sed -e "s|\\\$ARCH|$arch|g" $ADDONS/metrics-server/metrics-server.yaml ;;
        ingress) cat "$(dirname "$0")/../k8s/ingress/ingress-nginx.yaml" ;;
    esac
}

available() { k rollout status "deployment/$1" -n $SYS --timeout=2s; }
ds_ready() {
    k rollout status "daemonset/$1" -n "$2" --timeout=2s &&
        [ "$(k get "daemonset/$1" -n "$2" -o jsonpath='{.status.numberReady}')" -ge 1 ]
}
calico_unauthorized() {
    k get events -A --field-selector reason=FailedCreatePodSandBox -o jsonpath='{.items[*].message}' 2>/dev/null |
        grep 'calico.*nauthorized' >/dev/null
}

network() {
    local out
    # Só se conclui que o Calico falta quando o cluster o diz (NotFound), nunca por outro erro qualquer
    if out=$(k get daemonset/calico-node -n $SYS 2>&1); then
        if calico_unauthorized || [ "$(k get daemonset/calico-node -n $SYS -o jsonpath='{.status.numberReady}')" = 0 ]; then
            echo "  rede (Calico): a reiniciar para renovar as credenciais"
            k rollout restart daemonset/calico-node -n $SYS >/dev/null
        fi
    elif echo "$out" | grep -q NotFound; then
        echo "  rede (Calico): em falta (make clean); a repor. A 1.ª vez descarrega as imagens, 1-3 min"
        k apply -f $DATA/args/cni-network/cni.yaml >/dev/null
    else
        die "Não foi possível consultar o cluster: $out"
    fi
    wait_for "rede do cluster (Calico)" 600 ds_ready calico-node $SYS
}

node_reported() { # o kubelet já deu sinal de vida depois de ter arrancado, há <n> segundos?
    local age
    age=$(lease_age) && [ "$age" -lt "$(($(date +%s) - $1))" ]
}

# Logo depois de um arranque, o cluster ainda mostra o estado ANTIGO dos pods ("Ready"), mesmo que a rede e
# o DNS não funcionem. Reiniciam-se os componentes do sistema para que as esperas seguintes sejam fiáveis.
refresh_after_start() {
    local up_for started d
    up_for=$(ps -o etimes= -p "$(pgrep -xo kubelite)" | tr -d ' ')
    [ "$up_for" -lt 180 ] || return 0
    started=$(($(date +%s) - up_for))
    echo "  o MicroK8s acabou de arrancar: a confirmar a rede e o DNS de raiz"
    wait_for "nó a comunicar" 420 node_reported "$started"
    k rollout restart daemonset/calico-node -n $SYS >/dev/null 2>&1 || true
    sleep 2
    ! k get daemonset/calico-node -n $SYS >/dev/null 2>&1 || wait_for "rede renovada" 300 ds_ready calico-node $SYS
    for d in coredns hostpath-provisioner metrics-server; do
        k rollout restart "deployment/$d" -n $SYS >/dev/null 2>&1 || true
    done
    k rollout restart daemonset/nginx-ingress-microk8s-controller -n ingress >/dev/null 2>&1 || true
}

apply_addon() { # <nome> <manifesto> <deployment>
    if ! k get "deployment/$3" -n $SYS >/dev/null 2>&1; then
        echo "  $1: a instalar (kubectl apply)"
    fi
    manifest "$2" | k apply -f - >/dev/null
}

addons() {
    echo "  (1-3 min na primeira vez ou depois de make clean, segundos nas seguintes)"
    refresh_after_start
    network
    apply_addon "DNS (CoreDNS)" dns coredns
    apply_addon "armazenamento (hostpath)" storage hostpath-provisioner
    apply_addon "métricas (metrics-server)" metrics metrics-server
    wait_for "DNS (CoreDNS)" 600 available coredns
    wait_for "armazenamento (hostpath)" 600 available hostpath-provisioner
    wait_for "métricas (metrics-server)" 600 available metrics-server
}

ingress() {
    # Outro Ingress controller (por exemplo o Traefik do addon "ingress") a ocupar as portas 80/443 da máquina
    local other
    other=$(k get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{" "}{.spec.containers[*].ports[*].hostPort}{"\n"}{end}' |
        grep -E ' (80|443)( |$)| .* (80|443)( |$)' | grep -v '^ingress/nginx-ingress-microk8s' | cut -d' ' -f1 | head -1 || true)
    [ -z "$other" ] || die "As portas 80/443 já estão ocupadas por outro Ingress controller neste cluster ($other). PRD precisa delas livres (README, secção 9)."
    manifest ingress | k apply -f - >/dev/null
    wait_for "Ingress controller" 600 ds_ready nginx-ingress-microk8s-controller ingress
}

# Um "microk8s disable dns" antigo tira --cluster-dns ao kubelet, e só o root o pode repor (reiniciar o
# kubelet). Nesse caso indica-se o DNS diretamente nos pods: imprime o IP, ou nada se não for preciso.
dns_fallback() {
    if ! grep -q -- '^--cluster-dns=' $KUBELET_ARGS || ! grep -q -- '^--cluster-domain=' $KUBELET_ARGS; then
        k get service kube-dns -n $SYS -o jsonpath='{.spec.clusterIP}'
    fi
}

# ── Imagens (socket do containerd, sem "microk8s ctr") ───────────────
load() {
    local i=0 img start size
    echo "  $# imagens; poucos segundos cada (até 1 min numa máquina lenta)"
    for img in "$@"; do
        i=$((i + 1)) start=$SECONDS
        size=$($DOCKER image inspect -f '{{.Size}}' "$img" | awk '{printf "%d", $1 / 1048576}')
        echo "  ($i/$#) ${img##*/} — $size MB"
        $DOCKER save "$img" | ctr images import - >/dev/null || die "Falhou o carregamento de $img"
        echo "        ✓ $((SECONDS - start)) s"
    done
}

# ── Limpeza ──────────────────────────────────────────────────────────
remove_addons() {
    local a
    for a in ingress metrics storage dns; do
        echo "  a remover: $a"
        manifest $a | k delete --ignore-not-found --timeout=90s -f - >/dev/null 2>&1 || true
    done
}

wipe() {
    echo "  comando: $KUBECTL delete all --all --all-namespaces"
    k delete all --all --all-namespaces --timeout=120s || true
    # Sem a rede, um pod pode ficar preso em Terminating: força-se a saída
    k delete pods --all --all-namespaces --force --grace-period=0 2>/dev/null || true
}

prune() {
    # Os contentores acabados de apagar demoram uns segundos a largar as imagens: repete até não sobrar nada
    local i
    echo "  comando: ctr images prune --all (até 1 min)"
    for i in 1 2 3 4 5 6; do
        ctr images prune --all 2>&1 | sed -n 's/.*deleted image: \([a-z.]*\/[^ "\\@]*\).*/  removida \1/p' | sort -u
        [ -n "$(ctr images ls -q | grep -v '/pause' || true)" ] || return 0
        sleep 10
    done
    echo "  (as restantes estão em uso)"
}

cmd=${1:-}
shift || true
case $cmd in
    up) up ;;
    stop) stop_cluster ;;
    service-ok) service_ok ;;
    addons) addons ;;
    ingress) ingress ;;
    remove-addons) remove_addons ;;
    wipe) wipe ;;
    load) load "$@" ;;
    images) ctr images ls -q ;;
    rmi) ctr images rm "$@" ;;
    prune) prune ;;
    dns-fallback) dns_fallback ;;
    *) sed -n '2,13p' "$0"; exit 2 ;;
esac
