#!/usr/bin/env bash
# Preparação da máquina (uma única vez, depois de instalar o MicroK8s). O make corre-o sozinho, com sudo,
# na primeira vez que precisa de ligar ou parar o MicroK8s; também se pode correr à mão.
#
# Instala um pequeno serviço do systemd que liga e para o MicroK8s a pedido. Depois disto, "make run-stg",
# "make run-prd" e "make stop-cluster" ligam e param o cluster sozinhos, sem passwords.
#
# Segurança: o socket só pode ser usado pelo grupo do MicroK8s (que já administra o cluster) e o serviço só
# aceita duas palavras, "start" e "stop". Não executa nada que o utilizador envie, e o programa fica numa
# pasta onde só o root escreve. Usa só o systemd: não depende do polkit nem da versão do Ubuntu.
#
# Uso:  instalar-servico-microk8s.sh            instala (ou atualiza)
#       instalar-servico-microk8s.sh --remover  desinstala
set -euo pipefail

NAME=projeto-final-microk8s
PROG=/usr/local/sbin/$NAME
UNITS=/etc/systemd/system
SOCKET=/run/$NAME.sock

[ "$(id -u)" = 0 ] || { echo "✗ This step needs administrator rights (sudo) and is done once per machine (README, section 3.5)"; exit 1; }
command -v systemctl >/dev/null || { echo "✗ This machine does not use systemd"; exit 1; }

if [ "${1:-}" = --remover ]; then
    systemctl disable --now $NAME.socket 2>/dev/null || true
    rm -f $PROG $SOCKET $UNITS/$NAME.socket "$UNITS/$NAME@.service"
    systemctl daemon-reload
    echo "✓ Service removed"
    exit 0
fi

[ -d /snap/microk8s/current ] || { echo "✗ MicroK8s is not installed (README, section 3.4)"; exit 1; }
GROUP=microk8s
getent group $GROUP >/dev/null || GROUP=snap_microk8s
getent group $GROUP >/dev/null || { echo "✗ The MicroK8s group does not exist"; exit 1; }

umask 022
install -d -m 0755 /usr/local/sbin
cat >"$PROG.tmp" <<'EOF'
#!/bin/bash
# Liga ou para o MicroK8s. Instalado por scripts/instalar-servico-microk8s.sh (Projeto Final).
# Corre como root, com o pedido na entrada: só aceita "start" ou "stop".
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
DATA=/var/snap/microk8s/current
ctr() { timeout 30 /snap/microk8s/current/bin/ctr --address /var/snap/microk8s/common/run/containerd.sock -n k8s.io "$@"; }

start() {
    snap start --enable microk8s || return
    rm -f $DATA/var/lock/stopped.lock
}

stop() {
    # 1.º o kubelet, para não recriar os contentores; depois os contentores, com tempo para fecharem bem
    # (PostgreSQL); só no fim o resto. Sem --disable: volta a ligar-se quando a máquina arranca.
    snap stop microk8s.daemon-kubelite || return
    local t tasks i
    tasks=$(ctr tasks ls -q 2>/dev/null)
    for t in $tasks; do ctr tasks kill --signal SIGTERM "$t" >/dev/null 2>&1; done
    for i in 1 2 3 4 5 6 7 8; do
        ctr tasks ls 2>/dev/null | grep -q RUNNING || break
        sleep 1
    done
    for t in $tasks; do ctr tasks delete --force "$t" >/dev/null 2>&1; done
    snap stop microk8s || return
    systemctl kill --signal=SIGKILL snap.microk8s.daemon-containerd.service 2>/dev/null
    # Encaminhamento das portas 80/443 para pods que já não existem
    for t in iptables-legacy iptables; do
        command -v $t >/dev/null && $t -w 5 -t nat -F CNI-HOSTPORT-DNAT 2>/dev/null
    done
    return 0
}

read -r -t 5 -n 16 pedido || true
case "$pedido" in
    start | stop) ;;
    *) echo "error: unknown request"; exit 0 ;;
esac
exec 9>/run/projeto-final-microk8s.lock
flock -w 300 9 || { echo "error: another request in progress"; exit 0; }
if out=$($pedido 2>&1); then echo ok; else echo "error: $(echo "$out" | tail -1)"; fi
EOF
chmod 0755 "$PROG.tmp" && mv -f "$PROG.tmp" $PROG

cat >$UNITS/$NAME.socket <<EOF
[Unit]
Description=Projeto Final: start and stop MicroK8s (socket)

[Socket]
ListenStream=$SOCKET
SocketUser=root
SocketGroup=$GROUP
SocketMode=0660
Accept=yes
MaxConnections=4
RemoveOnStop=yes

[Install]
WantedBy=sockets.target
EOF
cat >"$UNITS/$NAME@.service" <<EOF
[Unit]
Description=Projeto Final: start and stop MicroK8s
CollectMode=inactive-or-failed

[Service]
Type=simple
ExecStart=$PROG
StandardInput=socket
StandardOutput=socket
StandardError=journal
EOF
systemctl daemon-reload
systemctl enable $NAME.socket >/dev/null 2>&1
systemctl restart $NAME.socket
echo "✓ Service installed: the $GROUP group can now start and stop MicroK8s with make, without passwords"
