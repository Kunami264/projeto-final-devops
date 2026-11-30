#!/usr/bin/env bash
# Prepara e limpa o MicroK8s SEM sudo: só precisa do grupo microk8s.
#
# Os comandos "microk8s enable", "microk8s disable" e "microk8s ctr" chamam sudo por dentro e pedem a
# password sem dizer porquê. Aqui não são usados:
#   - os addons são os mesmos manifestos do MicroK8s, aplicados com kubectl;
#   - as imagens são carregadas pelo socket do containerd, que o grupo microk8s pode usar.
# A única exceção é arrancar o MicroK8s quando está parado (ver "up"), e é explicada no ecrã.
#
# Uso: microk8s.sh up | addons | ingress | remove-addons | wipe | load IMAGEM... | images | rmi IMAGEM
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
running() {
    # Não se usa o código de saída de "microk8s status": é 0 mesmo com o MicroK8s parado
    K_TIMEOUT=8 k get --raw=/readyz --request-timeout=5s >/dev/null 2>&1
}

ask_root() { # <comando microk8s> <título>: mostra o comando e o motivo antes de o sudo pedir a password
    echo "===== [K8S] $2 ====="
    echo "  Comando:  sudo $1"
    echo "  Porquê:   o MicroK8s é um serviço do sistema (systemd) e o Ubuntu só deixa o root arrancá-lo."
    echo "  É o único passo da preparação do cluster que usa sudo, e só quando o MicroK8s não está a correr."
    if ! sudo -n true 2>/dev/null && [ ! -t 0 ]; then die "Não há terminal para pedir a password"; fi
    sudo $1 || die "Falhou: sudo $1"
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

up() {
    [ -d $SNAP ] || die "O MicroK8s não está instalado (README, secção 3.4)"
    [ -r $DATA/args/kubelet ] || die "O utilizador $(id -un) não está no grupo microk8s (README, secção 3.3). Depois de o adicionar, iniciar nova sessão."
    if running; then return; fi
    if [ -e $DATA/var/lock/stopped.lock ] || ! pgrep -x kubelite >/dev/null; then
        ask_root "microk8s start" "O MicroK8s está parado"
    elif ! wait_running 90; then
        # Processos a correr mas sem resposta (por exemplo, só parte dos serviços arrancou): reinicia-se tudo
        ask_root "snap restart microk8s" "O MicroK8s está a correr mas não responde"
    fi
    wait_running 300 || { diagnose; die "O MicroK8s não respondeu em 300 s"; }
    echo "  ✓ MicroK8s a responder"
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
    local tag image arch
    case $1 in
        dns) sed -e 's|\$ALLOWESCALATION|false|g' -e "s|\\\$NAMESERVERS|$(nameservers)|g" \
            -e 's|\$DNSIP|10.152.183.10|g' -e 's|\$CLUSTERDOMAIN|cluster.local|g' $ADDONS/dns/coredns.yaml ;;
        storage) sed -e "s|\\\$SNAP_COMMON|$COMMON|g" -e 's|\$RECLAIM_POLICY|Delete|g' \
            -e 's|\$DEFAULT_CLASS|true|g' $ADDONS/hostpath-storage/storage.yaml ;;
        metrics)
            case $(uname -m) in aarch64 | arm64) arch=arm64 ;; *) arch=amd64 ;; esac
            sed -e "s|\\\$ARCH|$arch|g" $ADDONS/metrics-server/metrics-server.yaml ;;
        ingress)
            tag=$(sed -n 's/^TAG="\(.*\)"/\1/p' $ADDONS/ingress/enable | head -1)
            image=$(sed -n 's/^IMAGE="\(.*\)"/\1/p' $ADDONS/ingress/enable | head -1)
            [ -n "$tag" ] && [ -n "$image" ] || die "Versão do Ingress não encontrada em $ADDONS/ingress/enable"
            sed -e "s|\\\$TAG|$tag|g" -e "s|\\\$IMAGE|$image|g" -e "s|\\\$DEFAULT_CERT|- ' '|g" \
                -e 's|\$EXTRA_ARGS|- --publish-status-address=127.0.0.1|g' $ADDONS/ingress/ingress.yaml ;;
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

node_reported() { # o kubelet já comunicou depois de <época>?
    local beat
    beat=$(k get nodes -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].lastHeartbeatTime}')
    [ "$(date -d "$beat" +%s)" -gt "$1" ]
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
        echo "  $1: a instalar (kubectl apply, sem sudo)"
    fi
    manifest "$2" | k apply -f - >/dev/null
}

addons() {
    echo "  (só kubectl, sem sudo; 1-3 min na primeira vez ou depois de make clean, segundos nas seguintes)"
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
