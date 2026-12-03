#!/usr/bin/env bash
# Prepara e limpa o MicroK8s só com as permissões do grupo microk8s.
#
#   - os addons são os manifestos que vêm com o MicroK8s, aplicados com kubectl;
#   - as imagens são carregadas pelo socket do containerd, que o grupo microk8s pode usar.
# Ligar e parar o MicroK8s é pedido ao serviço do systemd instalado por instalar-servico-microk8s.sh,
# através de um socket que só o grupo do MicroK8s pode usar. Se o serviço ainda não existir, o make
# instala-o na primeira vez (é o único passo com sudo, e é explicado antes de pedir a password).
#
# Mensagens em inglês e sem acentos (pedido do professor); comentários em português.
#
# Uso: microk8s.sh up | stop | service-ok | addons | ingress | remove-addons | wipe | load IMAGEM... | images | rmi IMAGEM
#      | prune | dns-fallback
set -euo pipefail

KUBECTL=${KUBECTL:-microk8s kubectl}
DOCKER=${DOCKER:-docker}
HERE=$(cd "$(dirname "$0")" && pwd)
SNAP=/snap/microk8s/current
DATA=/var/snap/microk8s/current
COMMON=/var/snap/microk8s/common
ADDONS=$COMMON/addons/core/addons
KUBELET_ARGS=$DATA/args/kubelet
SYS=kube-system
# Etiqueta que guarda, em cada imagem do cluster, o ID da imagem Docker de onde veio
ID_LABEL=projeto-final.docker-id

# Com limite: com o MicroK8s meio arrancado, o kubectl pode ficar pendurado para sempre
k() { timeout "${K_TIMEOUT:-150}" $KUBECTL "$@"; }
ctr() {
    "$SNAP/bin/ctr" --address "$COMMON/run/containerd.sock" --namespace k8s.io "$@"
}
die() { echo "✗ $*" >&2; exit 1; }
now() { date '+%H:%M:%S'; }

# wait_for <descrição> <limite em s> <comando de teste...>: mostra o tempo decorrido a cada 10 s
wait_for() {
    local what=$1 limit=$2 start=$SECONDS last=0 t
    shift 2
    until "$@" >/dev/null 2>&1; do
        t=$((SECONDS - start))
        [ "$t" -lt "$limit" ] || { diagnose; die "$what not ready after $limit s"; }
        if [ $((t - last)) -ge 10 ]; then
            last=$t
            echo "    $(now) waiting: $what ($t s, limit $limit s)"
        fi
        sleep 2
    done
    echo "  ✓ $what ($((SECONDS - start)) s)"
}

diagnose() {
    echo "----- diagnostics -----"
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
        echo "    $(now) waiting: MicroK8s to answer ($t s, limit $1 s)"
        sleep 5
    done
}

SERVICE_SOCKET=/run/projeto-final-microk8s.sock

service_ok() { [ -w $SERVICE_SOCKET ] && systemctl is-active --quiet projeto-final-microk8s.socket; }

service() { # start | stop: pede ao serviço e mostra o progresso
    local tmp pid start=$SECONDS t
    tmp=$(mktemp)
    python3 - "$SERVICE_SOCKET" "$1" >"$tmp" 2>&1 <<'PY' &
import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(420)
s.connect(sys.argv[1])
s.sendall((sys.argv[2] + "\n").encode())
print(s.makefile().read().strip() or "error: no answer from the service")
PY
    pid=$!
    while kill -0 $pid 2>/dev/null; do
        sleep 1
        t=$((SECONDS - start))
        [ $((t % 10)) -ne 0 ] || [ $t = 0 ] || echo "    $(now) waiting: MicroK8s $1 ($t s, limit 420 s)"
    done
    wait $pid || true
    if [ "$(cat "$tmp")" = ok ]; then rm -f "$tmp"; return 0; fi
    echo "✗ The service answered: $(tail -1 "$tmp")" >&2
    rm -f "$tmp"
    return 1
}

manual_setup() {
    echo "  An administrator can do it once, in the project folder:"
    echo "      sudo bash scripts/instalar-servico-microk8s.sh"
    die "Instructions in the README, section 3.5. Then run the make command again."
}

# Sem o serviço, o make instala-o (uma única vez): é o único passo que precisa de sudo, e diz-se porquê
need_service() {
    service_ok && return
    echo "===== [K8S] $1: one-time machine setup ====="
    echo "  Ubuntu only lets administrators start and stop MicroK8s. This installs a small system service"
    echo "  (scripts/instalar-servico-microk8s.sh) so that make can do it from now on, without passwords."
    echo "  It is the only step that uses sudo, and it runs once per machine."
    if sudo -n true 2>/dev/null; then
        sudo bash "$HERE/instalar-servico-microk8s.sh" || manual_setup
    elif [ -t 0 ] && id -nG | grep -qwE 'sudo|admin|wheel'; then
        echo "  sudo will ask for the password of $(id -un):"
        sudo bash "$HERE/instalar-servico-microk8s.sh" || manual_setup
    else
        echo "  ✗ The user $(id -un) cannot use sudo here (or there is no terminal to type the password)."
        manual_setup
    fi
    service_ok || manual_setup
}

up() {
    [ -d $SNAP ] || die "MicroK8s is not installed (README, section 3.4)"
    [ -r $DATA/args/kubelet ] || die "The user $(id -un) is not in the microk8s group (README, section 3.3). After adding it, start a new session."
    if running; then return; fi
    # Com os processos a correr pode estar só a acabar de arrancar: espera-se antes de o reiniciar
    if [ ! -e $DATA/var/lock/stopped.lock ] && pgrep -x kubelite >/dev/null; then
        if services_up && wait_running 90; then echo "  ✓ MicroK8s is answering"; return; fi
        need_service "MicroK8s is running but not answering"
        echo "===== [K8S] $(now) MicroK8s is not answering: restarting it ====="
        service stop || die "Could not stop MicroK8s"
    else
        need_service "MicroK8s is stopped"
        echo "===== [K8S] $(now) MicroK8s is stopped: starting it (usually 1-2 min) ====="
    fi
    service start || die "Could not start MicroK8s (journalctl -u 'projeto-final-microk8s@*')"
    wait_running 300 || { diagnose; die "MicroK8s did not answer within 300 s"; }
    echo "  ✓ MicroK8s is answering"
}

stop_cluster() {
    if [ -e $DATA/var/lock/stopped.lock ] || { ! running && ! pgrep -x kubelite >/dev/null; }; then
        echo "  MicroK8s is already stopped"
        return
    fi
    need_service "MicroK8s is running"
    echo "===== [K8S] $(now) Stopping MicroK8s (up to 1 min; data is kept) ====="
    service stop || die "Could not stop MicroK8s"
    echo "  ✓ MicroK8s stopped. make run-stg / run-prd start it again, and so does a machine restart"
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
        die "The '$1' manifest of this MicroK8s version has unknown variables: $(grep -oE '\$[A-Z_]{3,}' <<<"$out" | sort -u | tr '\n' ' ')"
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
        ingress) cat "$HERE/../k8s/ingress/ingress-nginx.yaml" ;;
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
            echo "  network (Calico): restarting it to renew its credentials"
            k rollout restart daemonset/calico-node -n $SYS >/dev/null
        fi
    elif echo "$out" | grep -q NotFound; then
        echo "  network (Calico): missing (make clean); restoring it. The first time it downloads its images"
        k apply -f $DATA/args/cni-network/cni.yaml >/dev/null
    else
        die "Could not query the cluster: $out"
    fi
    wait_for "cluster network (Calico)" 600 ds_ready calico-node $SYS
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
    echo "  MicroK8s has just started: checking the network and DNS from scratch"
    wait_for "node reporting" 420 node_reported "$started"
    k rollout restart daemonset/calico-node -n $SYS >/dev/null 2>&1 || true
    sleep 2
    ! k get daemonset/calico-node -n $SYS >/dev/null 2>&1 || wait_for "network renewed" 300 ds_ready calico-node $SYS
    for d in coredns hostpath-provisioner metrics-server; do
        k rollout restart "deployment/$d" -n $SYS >/dev/null 2>&1 || true
    done
    k rollout restart daemonset/nginx-ingress-microk8s-controller -n ingress >/dev/null 2>&1 || true
}

apply_addon() { # <nome> <manifesto> <deployment>
    if ! k get "deployment/$3" -n $SYS >/dev/null 2>&1; then
        echo "  $1: installing (kubectl apply)"
    fi
    manifest "$2" | k apply -f - >/dev/null
}

addons() {
    echo "  (seconds if already installed; the first time, or after make clean, the cluster downloads"
    echo "   their images, so it depends on the network)"
    refresh_after_start
    network
    apply_addon "DNS (CoreDNS)" dns coredns
    apply_addon "storage (hostpath)" storage hostpath-provisioner
    apply_addon "metrics (metrics-server)" metrics metrics-server
    wait_for "DNS (CoreDNS)" 600 available coredns
    wait_for "storage (hostpath)" 600 available hostpath-provisioner
    # O metrics-server só serve o HPA (escalar pela CPU): a aplicação não espera por ele. Até estar pronto,
    # o HPA mostra "cpu: <unknown>" e mantém 1 réplica.
    if available metrics-server >/dev/null 2>&1; then
        echo "  ✓ metrics (metrics-server)"
    else
        echo "  … metrics (metrics-server): starting in the background; only the HPA uses it (not waited for)"
    fi
}

ingress() {
    # Outro Ingress controller (por exemplo o Traefik do addon "ingress") a ocupar as portas 80/443 da máquina
    local other
    other=$(k get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{" "}{.spec.containers[*].ports[*].hostPort}{"\n"}{end}' |
        grep -E ' (80|443)( |$)| .* (80|443)( |$)' | grep -v '^ingress/nginx-ingress-microk8s' | cut -d' ' -f1 | head -1 || true)
    [ -z "$other" ] || die "Ports 80/443 are already used by another Ingress controller in this cluster ($other). PRD needs them free (README, section 9)."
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
# Cada imagem fica com a etiqueta ID_LABEL = ID da imagem Docker. Assim:
#   - uma imagem que já está no cluster, sem alterações, não volta a ser copiada;
#   - a promoção STG → PRD (a mesma imagem com outra tag) é só uma nova tag no cluster, sem cópia.
cluster_has() { [ -n "$(ctr images ls -q "name==$1,labels.\"$ID_LABEL\"==$2" 2>/dev/null)" ]; }

import_image() { # <imagem>: docker save | ctr import, com o tempo decorrido a cada 10 s
    local pid start=$SECONDS t
    # O ctr do MicroK8s (containerd 1.7) não tem "import --label": importa e só depois etiqueta.
    { $DOCKER save "$1" | ctr images import - >/dev/null &&
        ctr images label "$1" "$ID_LABEL=$2" >/dev/null; } &
    pid=$!
    while kill -0 $pid 2>/dev/null; do
        sleep 1
        t=$((SECONDS - start))
        [ $((t % 10)) -ne 0 ] || [ $t = 0 ] || ! kill -0 $pid 2>/dev/null ||
            echo "        $(now) still copying ($t s; this step is limited by the disk speed)"
    done
    wait $pid
}

load() {
    local i=0 img start size id src
    echo "  $# images; unchanged images are skipped"
    for img in "$@"; do
        i=$((i + 1)) start=$SECONDS
        id=$($DOCKER image inspect -f '{{.Id}}' "$img") || die "Image $img not found in Docker"
        id=${id#sha256:}
        size=$($DOCKER image inspect -f '{{.Size}}' "$img" | awk '{printf "%d", $1 / 1048576}')
        if cluster_has "$img" "$id"; then
            echo "  ($i/$#) ${img##*/} — already in the cluster, unchanged"
            continue
        fi
        src=$(ctr images ls -q "labels.\"$ID_LABEL\"==$id" 2>/dev/null | head -1)
        if [ -n "$src" ]; then
            ctr images tag --force "$src" "$img" >/dev/null &&
                ctr images label "$img" "$ID_LABEL=$id" >/dev/null || die "Could not tag $src as $img"
            echo "  ($i/$#) ${img##*/} — same image as ${src##*/}: tagged in the cluster, no copy"
            continue
        fi
        echo "  ($i/$#) ${img##*/} — $size MB, copying to the cluster ($(now))"
        import_image "$img" "$id" || die "Loading $img failed"
        echo "        ✓ $((SECONDS - start)) s"
    done
}

# ── Limpeza ──────────────────────────────────────────────────────────
remove_addons() {
    local a
    for a in ingress metrics storage dns; do
        echo "  removing: $a"
        manifest $a | k delete --ignore-not-found --timeout=90s -f - >/dev/null 2>&1 || true
    done
}

wipe() {
    echo "  command: $KUBECTL delete all --all --all-namespaces"
    k delete all --all --all-namespaces --timeout=120s || true
    # Sem a rede, um pod pode ficar preso em Terminating: força-se a saída
    k delete pods --all --all-namespaces --force --grace-period=0 2>/dev/null || true
}

prune() {
    # Os contentores acabados de apagar demoram uns segundos a largar as imagens: repete até não sobrar nada
    local i
    echo "  command: ctr images prune --all (up to 1 min)"
    for i in 1 2 3 4 5 6; do
        ctr images prune --all 2>&1 | sed -n 's/.*deleted image: \([a-z.]*\/[^ "\\@]*\).*/  removed \1/p' | sort -u
        [ -n "$(ctr images ls -q | grep -v '/pause' || true)" ] || return 0
        sleep 10
    done
    echo "  (the remaining ones are in use)"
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
    *) sed -n '2,14p' "$0"; exit 2 ;;
esac
