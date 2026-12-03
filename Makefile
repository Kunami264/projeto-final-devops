SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c

# ════════════════════════════════════════════════════════════════════
# VARIÁVEIS DE CONFIGURAÇÃO  (todas podem ser sobrepostas: make X VAR=valor)
# ════════════════════════════════════════════════════════════════════

PYTHON          ?= $(shell command -v python3.12 2>/dev/null || echo python3)
VENV_DIR        ?= .venv
VENV_PY         := $(VENV_DIR)/bin/python
STAMP_DEV       := $(VENV_DIR)/.installed-dev
STAMP_STG       := $(VENV_DIR)/.installed-stg

DOCKER          ?= docker
COMPOSE         ?= $(shell docker compose version >/dev/null 2>&1 && echo "docker compose" || echo "docker-compose")

CLUSTER         ?= $(shell if command -v snap >/dev/null 2>&1 || command -v microk8s >/dev/null 2>&1; then echo microk8s; elif command -v kind >/dev/null 2>&1; then echo kind; else echo microk8s; fi)
KIND_CLUSTER    ?= dev
MICROK8S        ?= microk8s

ifeq ($(CLUSTER),kind)
KUBECTL         ?= kubectl --context kind-$(KIND_CLUSTER)
KUBECONFIG_CMD  ?= kind get kubeconfig --name $(KIND_CLUSTER)
INGRESS_CLASS   ?= nginx
INGRESS_NS      ?= ingress-nginx
PRD_PORT        ?= 8443
PRD_PORT_SUFFIX := :$(PRD_PORT)
CLUSTER_HINT    := Create the cluster: kind create cluster --name $(KIND_CLUSTER)
dns_fallback     = true
cluster_up       = kind get clusters 2>/dev/null | grep -qx $(KIND_CLUSTER) || { echo "✗ kind cluster '$(KIND_CLUSTER)' does not exist. $(CLUSTER_HINT)"; exit 1; }; \
                   if [ "$$($(DOCKER) inspect -f '{{.State.Running}}' $(KIND_CLUSTER)-control-plane)" != true ]; then echo "===== [K8S] kind cluster stopped: starting it ====="; $(DOCKER) start $(KIND_CLUSTER)-control-plane >/dev/null; for i in $$(seq 1 60); do $(KUBECTL) get --raw=/readyz >/dev/null 2>&1 && break; sleep 2; done; fi;
cluster_images   = $(DOCKER) exec $(KIND_CLUSTER)-control-plane ctr -n k8s.io images ls -q
docker_containers = $(DOCKER) ps -a --format '{{.ID}} {{.Names}}' | grep -v ' $(KIND_CLUSTER)-control-plane$$' | cut -d' ' -f1
stop_cluster     = $(DOCKER) stop $(KIND_CLUSTER)-control-plane
load_images      = kind load docker-image $(1) --name $(KIND_CLUSTER)
unload_image     = $(DOCKER) exec $(KIND_CLUSTER)-control-plane ctr -n k8s.io images rm $(1)
prune_images     = $(DOCKER) exec $(KIND_CLUSTER)-control-plane ctr -n k8s.io images prune --all
# Namespaces do próprio cluster, que o make clean não apaga (no kind o armazenamento está em local-path-storage)
# kind (só para testes locais): a rede do kind (kindnet) não se repõe sozinha, por isso o delete all
# salta os namespaces do próprio cluster
SYSTEM_NS        := kube-system local-path-storage
delete_all       = for ns in $$($(KUBECTL) get namespaces -o jsonpath='{.items[*].metadata.name}'); do \
                     case " $(SYSTEM_NS) " in *" $$ns "*) continue ;; esac; \
                     echo "  $(KUBECTL) delete all --all -n $$ns"; $(KUBECTL) delete all --all -n $$ns; \
                   done
enable_ingress   = $(HELM) upgrade --install ingress-nginx ingress-nginx --repo https://kubernetes.github.io/ingress-nginx -n $(INGRESS_NS) --create-namespace --set controller.service.type=NodePort --wait --timeout 5m
disable_ingress  = $(HELM) uninstall ingress-nginx -n $(INGRESS_NS) --wait; $(KUBECTL) delete namespace $(INGRESS_NS) --ignore-not-found
# O kind já traz DNS e armazenamento por omissão
enable_addons    = true
disable_addons   = true
kill_ports       = { for p in $(1); do lsof -ti tcp:$$p | xargs kill; done; } >/dev/null 2>&1 || true
else
KUBECTL         ?= $(MICROK8S) kubectl
INGRESS_CLASS   ?= projeto-final
INGRESS_NS      ?= ingress
PRD_PORT        ?= 443
PRD_PORT_SUFFIX :=
CLUSTER_HINT    := Check its state: microk8s status --wait-ready
# Tudo com as permissões do grupo microk8s, sem root: ver scripts/microk8s.sh
MK8S             := KUBECTL="$(KUBECTL)" DOCKER="$(DOCKER)" bash scripts/microk8s.sh
cluster_up       = $(MK8S) up;
stop_cluster     = $(MK8S) stop
cluster_images   = $(MK8S) images
docker_containers = $(DOCKER) ps -qa
load_images      = $(MK8S) load $(1)
unload_image     = $(MK8S) rmi $(1)
prune_images     = $(MK8S) prune
# Apaga tudo, incluindo a rede (Calico) do kube-system; o run-stg/run-prd seguinte repõe-na
delete_all       = $(MK8S) wipe
enable_addons    = $(MK8S) addons
disable_addons   = $(MK8S) remove-addons
enable_ingress   = $(MK8S) ingress
disable_ingress  = true
dns_fallback     = $(MK8S) dns-fallback
kill_ports       = fuser -k $(foreach p,$(1),$(p)/tcp) >/dev/null 2>&1 || true
endif

KUBECONFIG_FILE ?= kubeconfig-make.yaml
KUBECONFIG_CMD  ?= $(MICROK8S) config
HELM            ?= helm --kubeconfig $(KUBECONFIG_FILE)
HELM_TIMEOUT    ?= 10m

RELEASE         := projeto-final
SERVICES        := service-users service-orders web

IMAGE_REPO      ?= ghcr.io/kunami264/projeto-final-devops
STG_TAG         ?= stg
PRD_TAG         ?= main

NAMESPACE_STG   := staging
NAMESPACE_PRD   := production
# Namespace do Keycloak de versões anteriores: só usado para o remover
NAMESPACE_LEGACY_AUTH := auth
NAMESPACE_OBS   := observability

# PRD — ponto de entrada HTTPS (Ingress)
# Os nomes *.localhost apontam sempre para a própria máquina: não é preciso DNS nem /etc/hosts
PRD_HOST        ?= projeto-final.localhost
PRD_URL         := https://$(PRD_HOST)$(PRD_PORT_SUFFIX)
TLS_SECRET      := projeto-final-tls
CERT_DIR        := .certs

SONAR_COMPOSE   := $(COMPOSE) --profile sonar
SONAR_URL       ?= http://localhost:9500
SONAR_USER      ?= admin
SONAR_PASSWORD  ?= ProjetoFinal.2026
SONAR_GATE      := Security
SONAR_ARCH      := $(shell case "$$(uname -m)" in (aarch64|arm64) echo aarch64 ;; (*) echo x64 ;; esac)

TRIVY_IMAGE     ?= aquasec/trivy:0.76.1
SECURITY_REPORTS := tests/security/reports

THIRD_PARTY_RE  := keycloak|postgres|prometheus|grafana|busybox|ingress
PIPELINE_COMPOSE_PROJECT := projeto-final-devops

DEMO_USERNAME   ?= admin
DEMO_PASSWORD   ?= admin
TOKEN_PATH      := /auth/token

# ════════════════════════════════════════════════════════════════════
# PORTAS / URLS
# ════════════════════════════════════════════════════════════════════

# DEV — Docker Compose
DEV_WEB_URL         := http://localhost:8000
DEV_USERS_URL       := http://localhost:8002
DEV_ORDERS_URL      := http://localhost:8001
DEV_JAEGER_URL      := http://localhost:16686
DEV_PROMETHEUS_URL  := http://localhost:9090
DEV_GRAFANA_URL     := http://localhost:3000

# STG — MicroK8s (port-forward; portas diferentes das de DEV para coexistirem)
STG_WEB_PORT            := 8100
STG_USERS_PORT          := 8102
STG_ORDERS_PORT         := 8101
STG_PORTS               := $(STG_WEB_PORT) $(STG_USERS_PORT) $(STG_ORDERS_PORT)

STG_WEB_URL             := http://127.0.0.1:$(STG_WEB_PORT)
STG_USERS_URL           := http://127.0.0.1:$(STG_USERS_PORT)
STG_ORDERS_URL          := http://127.0.0.1:$(STG_ORDERS_PORT)

# Observabilidade no cluster (só STG: sem Jaeger e sem métricas de PRD)
OBS_PROMETHEUS_PORT   := 9190
OBS_GRAFANA_PORT      := 3100
OBS_PORTS             := $(OBS_PROMETHEUS_PORT) $(OBS_GRAFANA_PORT)

# ════════════════════════════════════════════════════════════════════
# FUNÇÕES AUXILIARES
# ════════════════════════════════════════════════════════════════════

forward = $(KUBECTL) port-forward -n $(1) svc/$(2) $(3):$(4) >/dev/null 2>&1 &
wait_ports = for p in $(1); do \
		for i in $$(seq 1 60); do (exec 3<>/dev/tcp/127.0.0.1/$$p) 2>/dev/null && break; \
			[ $$i -eq 60 ] && { echo "✗ The port-forward on port $$p was not ready within 60 s"; exit 1; }; sleep 1; done; \
	done
# Comandos demorados: $(call progress,namespace,limite) comando  (mostra o comando, o tempo e os pods em falta)
progress = KUBECTL="$(KUBECTL)" bash scripts/progress.sh $(1) $(2)
helm_unstick = if $(HELM) status $(RELEASE) -n $(1) >/dev/null 2>&1 && ! $(HELM) history $(RELEASE) -n $(1) 2>/dev/null | grep -qw deployed; then echo "Release stuck from a previous attempt: removing it before installing."; $(HELM) uninstall $(RELEASE) -n $(1) --wait; fi
define docker_prune
	-$(DOCKER) system prune -af --volumes
	-$(DOCKER) network prune -f
	-$(DOCKER) builder prune -af
endef

cluster_clean_images = for img in $$($(cluster_images) 2>/dev/null | grep -E '$(1)' | grep -v '^sha256:'); do \
		$(call unload_image,$$img) >/dev/null 2>&1 && echo "  removed from the cluster: $$img" || true; \
	done

orphan_pvs = for pv in $$($(KUBECTL) get pv --no-headers 2>/dev/null | awk '$$6 ~ /^$(1)\// {print $$1}'); do \
		$(KUBECTL) delete pv $$pv --wait=false && echo "  removed orphan PV: $$pv"; \
	done

define k8s_state
	@echo "===== State after the cleanup ====="
	-@$(KUBECTL) get all,pvc,secret,ingress -n $(1) 2>&1 | head -3
	-@echo "  project images in the cluster: $$($(cluster_images) 2>/dev/null | grep -c '$(IMAGE_REPO)/' || true)"
	-$(DOCKER) system df
endef



prometheus_config_sum = { $(KUBECTL) get configmap prometheus-config -n $(NAMESPACE_OBS) -o jsonpath='{.data}' 2>/dev/null || true; } | cksum


rollout = echo "$(KUBECTL) rollout status deployment/$(1) -n $(2) --timeout=$(3)"; SECONDS=0; \
	$(KUBECTL) rollout status deployment/$(1) -n $(2) --timeout=$(3) || \
	{ [ $$SECONDS -lt 30 ] && $(KUBECTL) wait deployment/$(1) -n $(2) --for=condition=Available --timeout=$(3); } || { \
		echo "✗ $(1) was not ready within $(3). Diagnostics:"; \
		$(KUBECTL) get pods,pvc -n $(2) -o wide || true; \
		$(KUBECTL) describe pods -n $(2) -l app=$(1) | sed -n '/^Events:/,$$p' || true; \
		$(KUBECTL) logs -n $(2) deployment/$(1) --tail=30 || true; \
		exit 1; }

helm_diag = echo "✗ The deploy in $(1) was not ready within $(HELM_TIMEOUT). Diagnostics:"; \
	$(KUBECTL) get pods,pvc -n $(1) -o wide || true; \
	$(KUBECTL) get events -n $(1) --sort-by=.lastTimestamp | tail -30 || true; \
	for d in postgres-orders service-users service-orders; do \
		echo "----- logs $$d -----"; \
		$(KUBECTL) logs -n $(1) deployment/$$d --all-containers --tail=30 || true; \
	done; \
	$(KUBECTL) top nodes || true

image = $(IMAGE_REPO)/$(1):$(2)
build_images = DOCKER="$(DOCKER)" bash scripts/build-images.sh $(IMAGE_REPO) $(1) $(SERVICES)
comma := ,
space := $(subst ,, )

# Requisitos verificados ANTES de tocar no cluster: falha logo e diz o que correr
missing_images = for svc in $(SERVICES); do $(DOCKER) image inspect $(IMAGE_REPO)/$$svc:$(1) >/dev/null 2>&1 || { echo "  ✗ missing image $$svc:$(1)"; falta=1; }; done
# DNS indicado nos pods só quando o kubelet o perdeu (ver dns_fallback em scripts/microk8s.sh)
set_dns = ip=$$($(dns_fallback)); dns=(); if [ -n "$$ip" ]; then echo "  (the kubelet has no cluster DNS set: the pods get it directly, $$ip)"; dns=(--set dns.nameserver=$$ip); fi


ns_gone = for ns in $(1); do \
		[ "$$($(KUBECTL) get namespace $$ns -o jsonpath='{.status.phase}' 2>/dev/null)" = Terminating ] || continue; \
		echo "  waiting for namespace $$ns to finish deleting (up to 2 min)"; \
		$(call progress,$$ns,120s) $(KUBECTL) wait --for=delete namespace/$$ns --timeout=120s 2>/dev/null && continue; \
		echo "  ! $$ns is still Terminating: forcing the removal of its pods and volumes"; \
		$(KUBECTL) delete pods --all -n $$ns --force --grace-period=0 >/dev/null 2>&1 || true; \
		for pvc in $$($(KUBECTL) get pvc -n $$ns -o name 2>/dev/null); do \
			$(KUBECTL) patch $$pvc -n $$ns --type=merge -p '{"metadata":{"finalizers":null}}' >/dev/null 2>&1 || true; \
		done; \
		$(call progress,$$ns,120s) $(KUBECTL) wait --for=delete namespace/$$ns --timeout=120s 2>/dev/null || { \
			echo "✗ Namespace $$ns does not finish deleting. See what holds it: $(KUBECTL) get all,pvc -n $$ns"; exit 1; }; \
	done

ns_delete = $(KUBECTL) delete namespace $(1) --ignore-not-found --wait=false; $(call ns_gone,$(1))

.DEFAULT_GOAL := help

# Comandos demorados: hora de início logo no arranque e, na última linha, hora de fim e duração total
LONG_GOALS := build-dev run-dev test-dev build-stg run-stg test-stg integration-stg build-prd pull-prd run-prd \
	security security-pip-audit security-trivy security-images sonar cluster-addons run-infra \
	stop-cluster stop-infra stop-stg stop-prd clean clean-dev clean-stg clean-prd clean-infra clean-sonar
ifeq ($(MAKELEVEL),0)
ifneq ($(filter $(LONG_GOALS),$(MAKECMDGOALS)),)
MAKE_T0 := $(shell date +%s)
$(info ===== Started: $(shell date '+%Y-%m-%d %H:%M:%S') · make $(MAKECMDGOALS) =====)
endif
endif
finish = $(if $(and $(MAKE_T0),$(filter $@,$(lastword $(MAKECMDGOALS)))),t=$$(( $$(date +%s) - $(MAKE_T0) )); echo "===== Finished: $$(date '+%Y-%m-%d %H:%M:%S') · total time $$((t / 60)) min $$((t % 60)) s =====",true)

.PHONY: help check \
	build-dev run-dev test-dev demo-dev token-dev info-dev logs-dev stop-dev clean-dev \
	build-stg run-stg test-stg integration-stg prepare-prd demo-stg forward-stg info-stg stop-stg clean-stg \
	build-prd push-prd run-prd forward-prd status-prd info-prd stop-prd clean-prd \
	require-stg require-prd pull-prd \
	kubeconfig cluster-addons run-infra forward-infra stop-infra stop-cluster clean-infra \
	security security-pip-audit security-trivy security-images sonar sonar-up sonar-down clean-sonar \
	lint zip clean

# ════════════════════════════════════════════════════════════════════
# HELP
# ════════════════════════════════════════════════════════════════════

help: ## Lists all available commands
	@echo ""
	@echo "Flow:   build-dev → run-dev → test-dev   |   build-stg → run-stg → test-stg → run-prd"
	@echo "        (PRD uses the images validated in STG, but does not need STG running: make stop-stg stop-infra."
	@echo "         Without STG: make build-prd or make pull-prd, then make run-prd)"
	@echo "Tests:  test-dev (unit) · test-stg (integration and smoke, needs STG running)"
	@echo "        security (pip-audit, Trivy, SonarQube): only needs Docker, no environment running;"
	@echo "        one report per tool in $(SECURITY_REPORTS)"
	@echo ""
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-16s\033[0m %s\n", $$1, $$2}'

# Verifica, antes do primeiro build, os programas, as permissões e a memória da máquina.
check: ## Checks the machine prerequisites and permissions (run it before the first build)
	@echo "===== Prerequisites and permissions (cluster: $(CLUSTER)) ====="
	@ok=1; \
	need() { if command -v "$$1" >/dev/null 2>&1; then echo "  ✓ $$1"; else echo "  ✗ $$1 missing: $$2"; ok=0; fi; }; \
	need make "install it (README, section 3.2)"; \
	need git "install it (README, section 3.2)"; \
	need curl "install it (README, section 3.2)"; \
	need openssl "install it (README, section 3.2)"; \
	need $(PYTHON) "install it (README, section 3.2)"; \
	if $(PYTHON) -c 'import venv, ensurepip' >/dev/null 2>&1; then echo "  ✓ Python venv module"; \
	else echo "  ✗ Python venv module missing: install it (README, section 3.2)"; ok=0; fi; \
	need docker "install Docker Engine: https://docs.docker.com/engine/install/ubuntu/"; \
	if docker info >/dev/null 2>&1; then echo "  ✓ Docker available to the user"; \
	else echo "  ✗ the user $$USER cannot use Docker: add it to the docker group (README, section 3.3)"; ok=0; fi; \
	if $(COMPOSE) version >/dev/null 2>&1; then echo "  ✓ Docker Compose ($(COMPOSE))"; \
	else echo "  ✗ Docker Compose missing: install it (README, section 3.2)"; ok=0; fi; \
	need helm "install it (README, section 3.2)"; \
	if [ "$(CLUSTER)" = microk8s ]; then \
		need fuser "install the psmisc package (README, section 3.2)"; \
		if snap list microk8s >/dev/null 2>&1; then echo "  ✓ MicroK8s installed"; \
		else echo "  ✗ MicroK8s missing: install it (README, section 3.4)"; ok=0; fi; \
		if [ ! -r /var/snap/microk8s/current/args/kubelet ]; then echo "  ✗ the user $$USER cannot use MicroK8s: add it to the microk8s group (README, section 3.3)"; ok=0; \
		elif timeout 10 $(KUBECTL) get --raw=/readyz >/dev/null 2>&1; then echo "  ✓ MicroK8s running and available to the user"; \
		else echo "  ✓ MicroK8s stopped: the make commands start it"; fi; \
		if $(MK8S) service-ok; then echo "  ✓ make can start and stop MicroK8s"; \
		else echo "  ! make will install its MicroK8s service the first time it needs it (sudo, once; README, section 3.5)"; fi; \
	else need kind "https://kind.sigs.k8s.io/"; need kubectl "https://kubernetes.io/docs/tasks/tools/"; fi; \
	if [ -r /proc/meminfo ]; then \
		mem=$$(awk '/MemTotal/ {printf "%d", $$2/1024/1024 + 0.5}' /proc/meminfo); \
		if [ $$mem -ge 8 ]; then echo "  ✓ memory: $$mem GB"; \
		else echo "  ! memory: $$mem GB; 8 GB recommended (DEV and STG do not run at the same time; see the README)"; fi; \
	fi; \
	cpus=$$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 0); \
	if [ $$cpus -ge 4 ]; then echo "  ✓ CPU: $$cpus cores"; \
	elif [ $$cpus -ge 2 ]; then echo "  ! CPU: $$cpus cores; it works, but 4 are recommended"; \
	else echo "  ✗ CPU: $$cpus core; Kubernetes needs at least 2"; ok=0; fi; \
	disco=$$(df -Pk . | awk 'NR==2 {printf "%d", $$4/1024/1024}'); \
	if [ $$disco -ge 30 ]; then echo "  ✓ free disk: $$disco GB"; \
	elif [ $$disco -ge 15 ]; then echo "  ! free disk: $$disco GB; 30 GB recommended (Docker images, cluster images and volumes)"; \
	else echo "  ✗ free disk: $$disco GB; at least 15 GB needed"; ok=0; fi; \
	case "$$(uname -m)" in \
		x86_64|amd64|aarch64|arm64) echo "  ✓ architecture: $$(uname -m)" ;; \
		*) echo "  ✗ architecture $$(uname -m) not supported (only x86_64 and arm64)"; ok=0 ;; \
	esac; \
	if command -v systemd-detect-virt >/dev/null 2>&1; then echo "  ✓ virtualization: $$(systemd-detect-virt || true)"; fi; \
	if command -v timedatectl >/dev/null 2>&1; then \
		if timedatectl show -p NTPSynchronized --value 2>/dev/null | grep -qx yes; then echo "  ✓ clock synchronized (NTP)"; \
		else echo "  ! clock not synchronized: a wrong time invalidates the cluster and application tokens (README, section 3.1)"; fi; \
	fi; \
	if [ $$ok = 1 ]; then echo "===== Machine ready ✅ ====="; else echo "===== Fix the items marked with ✗ and run make check again ====="; exit 1; fi

# ════════════════════════════════════════════════════════════════════
# PYTHON — ambiente virtual (python -m venv .venv)
# ════════════════════════════════════════════════════════════════════

$(VENV_PY):
	@echo "===== [PYTHON] Creating the virtual environment in $(VENV_DIR) ====="
	$(PYTHON) -m venv --clear $(VENV_DIR)
	$(VENV_PY) -m pip install --quiet --upgrade pip

$(STAMP_DEV): requirements-dev.txt requirements-stg.txt requirements-prd.txt $(wildcard service-*/requirements*.txt) | $(VENV_PY)
	@echo "===== [PYTHON] Installing requirements-dev.txt ====="
	$(VENV_PY) -m pip install --quiet -r requirements-dev.txt
	@touch $@

$(STAMP_STG): requirements-stg.txt | $(VENV_PY)
	@echo "===== [PYTHON] Installing requirements-stg.txt ====="
	$(VENV_PY) -m pip install --quiet -r requirements-stg.txt
	@touch $@

# ════════════════════════════════════════════════════════════════════
# KUBERNETES — acesso do Helm ao cluster
# ════════════════════════════════════════════════════════════════════

kubeconfig: ## [K8S] Writes the kubeconfig used by Helm (starts MicroK8s if it is stopped)
	@$(cluster_up) \
	umask 077; \
	if $(KUBECONFIG_CMD) > $(KUBECONFIG_FILE).tmp 2> $(KUBECONFIG_FILE).err && [ -s $(KUBECONFIG_FILE).tmp ]; then \
		mv $(KUBECONFIG_FILE).tmp $(KUBECONFIG_FILE); rm -f $(KUBECONFIG_FILE).err; \
	else \
		echo "✗ Could not get the cluster kubeconfig ($(KUBECONFIG_CMD)):"; \
		sed 's/^/    /' $(KUBECONFIG_FILE).err; \
		rm -f $(KUBECONFIG_FILE).tmp $(KUBECONFIG_FILE).err; \
		echo "  $(CLUSTER_HINT)"; \
		exit 1; \
	fi

# ════════════════════════════════════════════════════════════════════
# DEV — Docker Compose
# ════════════════════════════════════════════════════════════════════

build-dev: $(STAMP_DEV) ## [DEV] Creates .venv (requirements-dev.txt) and builds the Docker images
	@echo "===== [DEV] Building the images ====="
	$(COMPOSE) build
	@echo "===== [DEV] Build done ✅  (next: make run-dev) ====="
	@$(finish)

run-dev: ## [DEV] Starts the local environment with Docker Compose
	@echo "===== [DEV] Starting Docker Compose ====="
	$(COMPOSE) up -d --wait
	@$(MAKE) --no-print-directory info-dev
	@$(finish)

info-dev: ## [DEV] Shows the addresses and credentials of the local environment
	@echo ""
	@echo "===== [DEV] Addresses and credentials ====="
	@echo "  BACKOFFICE (application)    $(DEV_WEB_URL)       $(DEMO_USERNAME) / $(DEMO_PASSWORD)"
	@echo "  Users API (Swagger)         $(DEV_USERS_URL)/docs  token: make token-dev"
	@echo "  Orders API (Swagger)        $(DEV_ORDERS_URL)/docs  token: make token-dev"
	@echo "  Grafana                     $(DEV_GRAFANA_URL)       admin / admin"
	@echo "  Prometheus                  $(DEV_PROMETHEUS_URL)       no login"
	@echo "  Jaeger (DEV only)           $(DEV_JAEGER_URL)      no login"
	@echo "  SonarQube (make security)   $(SONAR_URL)       $(SONAR_USER) / $(SONAR_PASSWORD)"
	@echo ""
	@echo "  Create/edit/delete customers and orders: on the site, or make demo-dev (README, section 6)"
	@echo ""

test-dev: $(STAMP_DEV) ## [DEV] Unit tests of service-users and service-orders (no environment needed; security tests: make security)
	@echo "===== [DEV] Unit tests: service-users ====="
	cd service-users && ../$(VENV_PY) -m pytest tests/ -v
	@echo "===== [DEV] Unit tests: service-orders ====="
	cd service-orders && ../$(VENV_PY) -m pytest tests/ -v
	@echo "===== [DEV] Unit tests passed ✅  (security tests, separate: make security) ====="
	@$(finish)

# Testes de segurança: separados dos unitários e dos de integração, porque não precisam de nenhum
# ambiente a correr (só do Docker). Cada ferramenta grava o seu relatório em tests/security/reports.
# Correm todos, mesmo que um falhe, e no fim mostra-se o resumo.
security: ## Security tests: pip-audit, Trivy (dependencies and images) and SonarQube; only Docker needed, one report per tool
	@rm -f $(SECURITY_REPORTS)/*.txt
	@rc=0; res=""; \
	for t in security-pip-audit security-trivy sonar security-images; do \
		if $(MAKE) --no-print-directory $$t; then res="$$res  ✓ $$t\n"; else res="$$res  ✗ $$t\n"; rc=1; fi; \
	done; \
	echo "===== [SECURITY] Summary ====="; printf "$$res"; \
	echo "  Reports in $(SECURITY_REPORTS):"; ls -1 $(SECURITY_REPORTS) 2>/dev/null | sed 's/^/    /'; \
	$(finish); exit $$rc

security-pip-audit: $(STAMP_STG) ## Security: Python dependencies of each service (pip-audit)
	@echo "===== [SECURITY] pip-audit: Python dependencies (reports: $(SECURITY_REPORTS)/pip-audit_*.txt) ====="
	TRIVY_IMAGE=$(TRIVY_IMAGE) TRIVY_IMAGES= $(VENV_PY) -m pytest tests/security -v -k pip_audit
	@$(finish)

security-trivy: $(STAMP_STG) ## Security: Python dependencies with the Trivy database (Trivy fs)
	@echo "===== [SECURITY] Trivy: Python dependencies (report: $(SECURITY_REPORTS)/trivy_dependencies.txt) ====="
	TRIVY_IMAGE=$(TRIVY_IMAGE) TRIVY_IMAGES= $(VENV_PY) -m pytest tests/security -v -k trivy_dependencias
	@$(finish)

security-images: $(STAMP_STG) ## Security: the built images (Trivy, tags stg and main); no cluster needed
	@imgs=$$($(DOCKER) images --format '{{.Repository}}:{{.Tag}}' | { grep -E '^$(IMAGE_REPO)/[^:]+:($(STG_TAG)|$(PRD_TAG))$$' || true; } | sort -u | tr '\n' ' '); \
	if [ -z "$$imgs" ]; then echo "===== [SECURITY] Trivy, images: none built yet (make build-prd or make build-stg), step skipped ====="; exit 0; fi; \
	echo "===== [SECURITY] Trivy: images $$imgs(reports: $(SECURITY_REPORTS)/trivy_image_*.txt) ====="; \
	TRIVY_IMAGE=$(TRIVY_IMAGE) TRIVY_IMAGES="$$imgs" $(VENV_PY) -m pytest tests/security -v -k trivy_imagem
	@$(finish)

sonar: sonar-up $(STAMP_STG) ## Security: vulnerabilities and quality of the Python code (SonarQube)
	@echo "===== [SECURITY] SonarQube: Python code analysis (report: $(SECURITY_REPORTS)/sonarqube.txt) ====="
	@mkdir -p $(SECURITY_REPORTS)
	@TOKEN_NAME=make-$$(date +%s); \
	TOKEN=$$(curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/user_tokens/generate -d name=$$TOKEN_NAME \
		| $(VENV_PY) -c 'import json, sys; print(json.load(sys.stdin)["token"])'); \
	trap "curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/user_tokens/revoke -d name=$$TOKEN_NAME >/dev/null; $(SONAR_COMPOSE) stop sonarqube >/dev/null 2>&1" EXIT; \
	$(VENV_DIR)/bin/pysonar --sonar-host-url $(SONAR_URL) --sonar-token "$$TOKEN" \
		-Dsonar.scanner.arch=$(SONAR_ARCH) -Dsonar.qualitygate.wait=true && rc=0 || rc=$$?; \
	{ echo "# SonarQube — projeto-final ($$(date '+%Y-%m-%d %H:%M'))"; \
	  curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) "$(SONAR_URL)/api/qualitygates/project_status?projectKey=projeto-final" \
		| $(VENV_PY) -c 'import json,sys; print("Quality gate:", json.load(sys.stdin)["projectStatus"]["status"])'; \
	  curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) "$(SONAR_URL)/api/issues/search?componentKeys=projeto-final&resolved=false&ps=500" \
		| $(VENV_PY) -c 'import json,sys; d=json.load(sys.stdin); print("Open issues:", d["total"]); [print("-", i["component"].split(":",1)[-1], "L%s" % i.get("line","-"), i["message"]) for i in d["issues"]]'; \
	} > $(SECURITY_REPORTS)/sonarqube.txt 2>&1 || true; \
	cat $(SECURITY_REPORTS)/sonarqube.txt; \
	echo "  (SonarQube stopped to free memory; dashboard: make sonar-up and $(SONAR_URL))"; \
	exit $$rc
	@$(finish)

sonar-up: ## Starts the local SonarQube and sets up the security quality gate
	@echo "===== [SONARQUBE] Starting the server ($(SONAR_URL)) ====="
	@$(SONAR_COMPOSE) up -d --quiet-pull sonarqube
	@for i in $$(seq 1 60); do \
		curl -fsS $(SONAR_URL)/api/system/status 2>/dev/null | grep -q '"status":"UP"' && break; \
		if [ $$i -eq 60 ]; then echo "✗ SonarQube was not ready at $(SONAR_URL)"; exit 1; fi; \
		sleep 5; \
	done
	@if [ "$$(curl -s -o /dev/null -w '%{http_code}' -u admin:admin $(SONAR_URL)/api/user_tokens/search)" = 200 ] \
		&& [ "$(SONAR_USER):$(SONAR_PASSWORD)" != "admin:admin" ]; then \
		curl -fsS -u admin:admin -X POST $(SONAR_URL)/api/users/change_password \
			-d login=admin -d previousPassword=admin --data-urlencode "password=$(SONAR_PASSWORD)"; \
	fi
	@if [ "$$(curl -s -o /dev/null -w '%{http_code}' -u $(SONAR_USER):$(SONAR_PASSWORD) $(SONAR_URL)/api/user_tokens/search)" != 200 ]; then \
		echo "✗ SonarQube rejected the credentials of '$(SONAR_USER)'. Give the current password: make <target> SONAR_PASSWORD=..."; \
		exit 1; \
	fi
	@# Quality gate "Security": falha só com problemas de segurança. O SonarQube junta condições
	@# de "código novo" (cobertura, duplicação) a cada gate criado; são retiradas aqui, em cada execução.
	@curl -fsS -o /dev/null -u $(SONAR_USER):$(SONAR_PASSWORD) -G $(SONAR_URL)/api/qualitygates/show \
		--data-urlencode "name=$(SONAR_GATE)" 2>/dev/null \
		|| curl -fsS -o /dev/null -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/qualitygates/create \
			--data-urlencode "name=$(SONAR_GATE)"
	@for id in $$(curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) -G $(SONAR_URL)/api/qualitygates/show --data-urlencode "name=$(SONAR_GATE)" \
		| $(PYTHON) -c 'import json,sys; [print(c["id"]) for c in json.load(sys.stdin).get("conditions", []) if c["metric"] != "software_quality_security_issues"]'); do \
		curl -fsS -o /dev/null -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/qualitygates/delete_condition -d id=$$id; \
	done
	@curl -fsS -u $(SONAR_USER):$(SONAR_PASSWORD) -G $(SONAR_URL)/api/qualitygates/show --data-urlencode "name=$(SONAR_GATE)" \
		| grep -q software_quality_security_issues \
		|| curl -fsS -o /dev/null -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/qualitygates/create_condition \
			--data-urlencode "gateName=$(SONAR_GATE)" -d metric=software_quality_security_issues -d op=GT -d error=0
	@curl -fsS -o /dev/null -u $(SONAR_USER):$(SONAR_PASSWORD) -X POST $(SONAR_URL)/api/qualitygates/set_as_default \
		--data-urlencode "name=$(SONAR_GATE)"

sonar-down: ## Stops SonarQube (keeps previous analyses)
	$(SONAR_COMPOSE) stop sonarqube

clean-sonar: ## Removes SonarQube: container, volumes (analyses) and image
	-$(SONAR_COMPOSE) rm -fsv sonarqube
	-for v in sonarqube-data sonarqube-extensions sonarqube-logs; do \
		$(DOCKER) volume ls -q --filter label=com.docker.compose.volume=$$v | xargs -r $(DOCKER) volume rm; \
	done
	-$(DOCKER) image ls -q sonarqube | xargs -r $(DOCKER) image rm
	rm -rf .scannerwork
	@$(finish)

demo-dev: ## [DEV] Creates, edits and deletes a user and an order (full cycle)
	@USERS_URL=$(DEV_USERS_URL) ORDERS_URL=$(DEV_ORDERS_URL) \
		$(PYTHON) scripts/demo.py --username '$(DEMO_USERNAME)' --password '$(DEMO_PASSWORD)'

token-dev: $(STAMP_DEV) ## [DEV] Prints an access token (for Swagger or curl)
	@$(VENV_PY) scripts/get_token.py --token-url $(DEV_USERS_URL)$(TOKEN_PATH) \
		--username '$(DEMO_USERNAME)' --password '$(DEMO_PASSWORD)'

logs-dev: ## [DEV] Follows the container logs
	$(COMPOSE) logs -f

stop-dev: ## [DEV] Stops the containers, SonarQube included (keeps data and images)
	@echo "===== [DEV] Stopping Docker Compose (SonarQube included) ====="
	$(SONAR_COMPOSE) down

clean-dev: ## [DEV] Full Docker cleanup: compose down, stop, system/volume/network/builder prune, .venv and temporary files
	@echo "===== [CLEAN DEV] Docker Compose: containers, volumes, images and orphans ====="
	-$(COMPOSE) -f docker-compose.yml down -v --rmi all --remove-orphans
	-$(COMPOSE) -p $(PIPELINE_COMPOSE_PROJECT) down -v --rmi all --remove-orphans
	@echo "===== [CLEAN DEV] Stopping all containers ====="
	-$(DOCKER) stop $$($(docker_containers)) 2>/dev/null || true
	@echo "===== [CLEAN DEV] Docker: images, containers, volumes, networks and build cache ====="
	-$(DOCKER) system prune -af --volumes
	-$(DOCKER) volume prune -af
	-$(DOCKER) network prune -f
	-$(DOCKER) builder prune -af
	@echo "===== [CLEAN DEV] Virtual environment and temporary files ====="
	rm -rf $(VENV_DIR) venv .pytest_cache .coverage htmlcov
	find . -type d \( -name "__pycache__" -o -name ".pytest_cache" \) -prune -exec rm -rf {} +
	find . -type f \( -name "*.pyc" -o -name "*.pid" -o -name "*.log" -o -name "*.db" \) -not -path "./.git/*" -delete
	@echo "===== [CLEAN DEV] Docker disk usage after the cleanup ====="
	-$(DOCKER) system df
	@$(finish)

# ════════════════════════════════════════════════════════════════════
# INFRAESTRUTURA DO CLUSTER — Observabilidade de STG (Prometheus + Grafana)
# (aplicada por run-stg; PRD não tem observabilidade)
# ════════════════════════════════════════════════════════════════════

cluster-addons: kubeconfig ## [K8S] Installs what STG and PRD need in the cluster (DNS, storage, metrics for the HPA)
	@echo "===== [K8S] Cluster add-ons (DNS, storage and metrics) ====="
	@$(enable_addons)
	@if $(KUBECTL) get namespace $(NAMESPACE_LEGACY_AUTH) >/dev/null 2>&1; then \
		echo "===== [K8S] Removing Keycloak from a previous version of the project (namespace $(NAMESPACE_LEGACY_AUTH)) ====="; \
		$(call ns_delete,$(NAMESPACE_LEGACY_AUTH)); \
	fi
	@$(finish)

run-infra: cluster-addons ## [STG] Applies STG observability (Prometheus and Grafana); PRD does not use it
	@$(call ns_gone,$(NAMESPACE_OBS))
	@echo "===== [K8S] Observability (namespace $(NAMESPACE_OBS)) ====="
	@antes=$$($(prometheus_config_sum)); \
	$(KUBECTL) apply \
		-f k8s/observability/namespace.yaml \
		-f k8s/observability/networkpolicy.yaml \
		-f k8s/observability/prometheus.yaml \
		-f k8s/observability/grafana.yaml; \
	depois=$$($(prometheus_config_sum)); \
	if [ "$$antes" != "$$(printf '' | cksum)" ] && [ "$$antes" != "$$depois" ]; then \
		echo "===== [K8S] Prometheus configuration changed: restarting it to load it ====="; \
		$(KUBECTL) rollout restart deployment/prometheus -n $(NAMESPACE_OBS); \
	fi
	@$(set_dns); if [ -n "$$ip" ]; then for d in prometheus grafana; do \
		$(KUBECTL) patch deployment/$$d -n $(NAMESPACE_OBS) --type=merge -p "{\"spec\":{\"template\":{\"spec\":{\"dnsPolicy\":\"None\",\"dnsConfig\":{\"nameservers\":[\"$$ip\"],\"searches\":[\"$(NAMESPACE_OBS).svc.cluster.local\",\"svc.cluster.local\",\"cluster.local\"],\"options\":[{\"name\":\"ndots\",\"value\":\"5\"}]}}}}}" >/dev/null; done; fi
	@echo "===== [K8S] Waiting for them to be ready (up to 5 min each; the first time downloads the images) ====="
	@$(call rollout,prometheus,$(NAMESPACE_OBS),300s)
	@$(call rollout,grafana,$(NAMESPACE_OBS),300s)
	@$(finish)

forward-infra: kubeconfig ## [K8S] Port-forward to Grafana and Prometheus (STG observability)
	@echo ""
	@echo "===== [K8S] STG observability (PRD has none) ====="
	@echo "  Grafana                   http://localhost:$(OBS_GRAFANA_PORT)      admin / admin"
	@echo "  Prometheus                http://localhost:$(OBS_PROMETHEUS_PORT)      no login"
	@echo "  Ctrl+C to exit."
	@echo ""
	@$(call kill_ports,$(OBS_PORTS)); \
	trap '$(call kill_ports,$(OBS_PORTS))' EXIT INT TERM; \
	$(call forward,$(NAMESPACE_OBS),grafana,$(OBS_GRAFANA_PORT),3000) \
	$(call forward,$(NAMESPACE_OBS),prometheus,$(OBS_PROMETHEUS_PORT),9090) \
	wait

stop-cluster: ## [K8S] Stops the cluster and frees all its memory (keeps data); run-stg / run-prd start it again
	@$(stop_cluster)
	@$(finish)

stop-infra: ## [STG] Removes STG observability (Prometheus and Grafana) to free memory; PRD does not need it
	@$(MAKE) --no-print-directory kubeconfig
	-@$(call ns_delete,$(NAMESPACE_OBS))
	@$(call kill_ports,$(OBS_PORTS))
	@$(finish)

clean-infra: ## [K8S] Removes monitoring, the Ingress controller, cluster RBAC, third-party images and the add-ons installed by the project
	@echo "===== [CLEAN K8S] Namespace $(NAMESPACE_OBS) (PVCs included) and Keycloak from previous versions ====="
	@$(MAKE) --no-print-directory kubeconfig
	-@$(call ns_delete,$(NAMESPACE_OBS) $(NAMESPACE_LEGACY_AUTH))
	@echo "===== [CLEAN K8S] Prometheus cluster resources ====="
	-$(KUBECTL) delete clusterrolebinding prometheus-scraper --ignore-not-found
	-$(KUBECTL) delete clusterrole prometheus-scraper --ignore-not-found
	@echo "===== [CLEAN K8S] Ingress controller ====="
	-$(disable_ingress)
	@echo "===== [CLEAN K8S] Third-party images loaded in the cluster ====="
	-@for img in $$($(cluster_images) 2>/dev/null | grep -E '$(THIRD_PARTY_RE)' | grep -v '^sha256:'); do \
		$(call unload_image,$$img) >/dev/null 2>&1 && echo "  removed $$img" || true; \
	done
	@echo "===== [CLEAN K8S] Add-ons installed by the project (Ingress, metrics, storage, DNS) ====="
	-$(disable_addons)
	@$(finish)

# ════════════════════════════════════════════════════════════════════
# STG — MicroK8s + Helm  (ambiente onde se testa antes de promover para PRD)
# ════════════════════════════════════════════════════════════════════

build-stg: ## [STG] Builds the STG images (with the PRD packages), in parallel; only Docker, no cluster needed
	@if [ -n "$$($(COMPOSE) ps -q 2>/dev/null)" ]; then \
		echo "! DEV is running and competes with STG for memory. Suggestion: make stop-dev (or make clean-dev) before make run-stg."; \
	fi
	@$(MAKE) --no-print-directory $(STAMP_STG)
	@echo "===== [STG] Building $(IMAGE_REPO)/{$(subst $(space),$(comma),$(SERVICES))}:$(STG_TAG) ====="
	@$(call build_images,$(STG_TAG))
	helm lint ./helm -f ./helm/values-staging.yaml
	@echo "===== [STG] Build done ✅  (next: make run-stg) ====="
	@$(finish)

require-stg:
	@falta=0; $(call missing_images,$(STG_TAG)); \
	if [ $$falta = 1 ]; then echo "✗ STG cannot start yet. Run first:"; echo "      make build-stg"; exit 1; fi

run-stg: require-stg run-infra ## [STG] Loads the images into the cluster and deploys Staging (needs: make build-stg)
	@echo "===== [STG] Loading the images into the cluster ($(CLUSTER)) ====="
	@$(call load_images,$(foreach s,$(SERVICES),$(IMAGE_REPO)/$(s):$(STG_TAG)))
	@echo "===== [STG] Deploy via Helm ====="
	@$(call ns_gone,$(NAMESPACE_STG))
	@$(call helm_unstick,$(NAMESPACE_STG))
	@$(set_dns); $(call progress,$(NAMESPACE_STG),$(HELM_TIMEOUT)) $(HELM) upgrade --install $(RELEASE) ./helm "$${dns[@]}" \
		-n $(NAMESPACE_STG) --create-namespace \
		-f ./helm/values-staging.yaml \
		--set image.tag=$(STG_TAG) \
		--wait --timeout $(HELM_TIMEOUT) || { $(call helm_diag,$(NAMESPACE_STG)); exit 1; }
	$(KUBECTL) get pods,svc -n $(NAMESPACE_STG)
	@$(MAKE) --no-print-directory info-stg
	@$(finish)

info-stg: ## [STG] Shows how to reach Staging
	@echo ""
	@echo "===== [STG] Staging ready ✅ ====="
	@echo "  Validate it (integration + smoke)         make test-stg"
	@echo "  Create/edit/delete users and orders       make demo-stg"
	@echo "  Backoffice and APIs (port-forward)        make forward-stg"
	@echo "  Grafana / Prometheus                      make forward-infra"
	@echo ""

test-stg: integration-stg ## [STG] Integration and smoke tests; if they pass, promotes the images to PRD (stg → main)
	@echo "===== [STG] ✅ Staging validated: promoting the images to PRD ====="
	@$(MAKE) --no-print-directory prepare-prd
	@$(finish)

integration-stg: kubeconfig $(STAMP_STG) ## [STG] Only the integration and smoke tests against Staging (does not prepare PRD)
	@echo "===== [STG] Opening port-forwards and running the tests ====="
	@$(call kill_ports,$(STG_PORTS)); \
	trap '$(call kill_ports,$(STG_PORTS))' EXIT; \
	$(call forward,$(NAMESPACE_STG),service-users,$(STG_USERS_PORT),8002) \
	$(call forward,$(NAMESPACE_STG),service-orders,$(STG_ORDERS_PORT),8001) \
	$(call forward,$(NAMESPACE_STG),web,$(STG_WEB_PORT),8080) \
	$(call wait_ports,$(STG_PORTS)); \
	WEB_URL=$(STG_WEB_URL) \
	USERS_URL=$(STG_USERS_URL) \
	ORDERS_URL=$(STG_ORDERS_URL) \
	$(VENV_PY) -m pytest tests/integration/ tests/smoke/ -v
	@$(finish)

prepare-prd: ## [STG→PRD] Promotes the images validated in STG to PRD (docker tag stg → main, no rebuild)
	@echo "===== [STG→PRD] Promoting the validated images ($(STG_TAG) → $(PRD_TAG), no rebuild) ====="
	@for svc in $(SERVICES); do \
		$(DOCKER) image inspect $(IMAGE_REPO)/$$svc:$(STG_TAG) >/dev/null 2>&1 || { echo "✗ Missing image $$svc:$(STG_TAG): make build-stg"; exit 1; }; \
		$(DOCKER) tag $(IMAGE_REPO)/$$svc:$(STG_TAG) $(IMAGE_REPO)/$$svc:$(PRD_TAG); \
	done
	@echo "===== [STG] ✅ Images promoted. STG is no longer needed: make stop-stg stop-infra (frees memory), then make run-prd ====="

demo-stg: kubeconfig ## [STG] Creates, edits and deletes a user and an order in Staging
	@$(call kill_ports,$(STG_PORTS)); \
	trap '$(call kill_ports,$(STG_PORTS))' EXIT; \
	$(call forward,$(NAMESPACE_STG),service-users,$(STG_USERS_PORT),8002) \
	$(call forward,$(NAMESPACE_STG),service-orders,$(STG_ORDERS_PORT),8001) \
	$(call wait_ports,$(STG_USERS_PORT) $(STG_ORDERS_PORT)); \
	USERS_URL=$(STG_USERS_URL) ORDERS_URL=$(STG_ORDERS_URL) \
	$(PYTHON) scripts/demo.py --username '$(DEMO_USERNAME)' --password '$(DEMO_PASSWORD)'

forward-stg: kubeconfig ## [STG] Port-forward to the Staging site and APIs (manual use)
	@echo ""
	@echo "===== [STG] Port-forward active ====="
	@echo "  BACKOFFICE (application)    $(STG_WEB_URL)       $(DEMO_USERNAME) / $(DEMO_PASSWORD)"
	@echo "  Users API (Swagger)         $(STG_USERS_URL)/docs"
	@echo "  Orders API (Swagger)        $(STG_ORDERS_URL)/docs"
	@echo "  Token (login)               $(STG_USERS_URL)$(TOKEN_PATH)"
	@echo "  Ctrl+C to exit."
	@echo ""
	@$(call kill_ports,$(STG_PORTS)); \
	trap '$(call kill_ports,$(STG_PORTS))' EXIT INT TERM; \
	$(call forward,$(NAMESPACE_STG),web,$(STG_WEB_PORT),8080) \
	$(call forward,$(NAMESPACE_STG),service-users,$(STG_USERS_PORT),8002) \
	$(call forward,$(NAMESPACE_STG),service-orders,$(STG_ORDERS_PORT),8001) \
	wait

stop-stg: ## [STG] Removes the Staging release (keeps namespace, images and infrastructure)
	@$(MAKE) --no-print-directory kubeconfig
	@if $(HELM) status $(RELEASE) -n $(NAMESPACE_STG) >/dev/null 2>&1; then $(call progress,$(NAMESPACE_STG),5m) $(HELM) uninstall $(RELEASE) -n $(NAMESPACE_STG) --wait || true; else echo "  the application is not installed in $(NAMESPACE_STG)"; fi
	@$(finish)

clean-stg: ## [STG] Full STG cleanup (as in the classes): release, namespace, orphan PVs, images and Docker cache
	@echo "===== [CLEAN STG] Stopping and removing the application (Helm) ====="
	@$(MAKE) --no-print-directory kubeconfig
	@if $(HELM) status $(RELEASE) -n $(NAMESPACE_STG) >/dev/null 2>&1; then $(call progress,$(NAMESPACE_STG),5m) $(HELM) uninstall $(RELEASE) -n $(NAMESPACE_STG) --wait || true; else echo "  the application is not installed in $(NAMESPACE_STG)"; fi
	@echo "===== [CLEAN STG] Namespace $(NAMESPACE_STG): pods, services, volumes (PVC), secrets, network policies ====="
	-@$(call ns_delete,$(NAMESPACE_STG))
	@echo "===== [CLEAN STG] Orphan persistent volumes ====="
	-@$(call orphan_pvs,$(NAMESPACE_STG))
	@echo "===== [CLEAN STG] Project images in the cluster (all tags) ====="
	-@$(call cluster_clean_images,$(IMAGE_REPO)/)
	@echo "===== [CLEAN STG] Docker: images built for STG, stopped containers, networks and build cache ====="
	-@for img in $$($(DOCKER) images --format '{{.Repository}}:{{.Tag}}' | grep '^$(IMAGE_REPO)/'); do \
		$(DOCKER) image rm -f $$img >/dev/null 2>&1 && echo "  removed from Docker: $$img" || true; \
	done
	$(docker_prune)
	@echo "===== [CLEAN STG] Port-forwards ====="
	@$(call kill_ports,$(STG_PORTS))
	$(call k8s_state,$(NAMESPACE_STG))
	@$(finish)

# ════════════════════════════════════════════════════════════════════
# PRD — MicroK8s + Helm + Ingress HTTPS
# ════════════════════════════════════════════════════════════════════

push-prd: ## [PRD] (optional) Pushes the images promoted by STG to the registry (needs docker login ghcr.io)
	@for svc in $(SERVICES); do \
		$(DOCKER) push $(IMAGE_REPO)/$$svc:$(PRD_TAG); \
	done

build-prd: ## [PRD] Builds the PRD images directly (without STG), in parallel; only Docker, no cluster needed
	@echo "===== [PRD] Building $(IMAGE_REPO)/{$(subst $(space),$(comma),$(SERVICES))}:$(PRD_TAG) ====="
	@$(call build_images,$(PRD_TAG))
	helm lint ./helm -f ./helm/values-production.yaml
	@echo "===== [PRD] Build done ✅  (next: make run-prd; optional: make push-prd) ====="
	@$(finish)

pull-prd: ## [PRD] Pulls the PRD images from the registry (instead of building them here)
	@for svc in $(SERVICES); do \
		$(DOCKER) pull $(IMAGE_REPO)/$$svc:$(PRD_TAG) || { echo "✗ Could not pull $$svc:$(PRD_TAG) (docker login ghcr.io, or push them first with make push-prd)"; exit 1; }; \
	done
	@$(finish)

require-prd:
	@echo "===== [PRD] Requirements ====="
	@falta=0; $(call missing_images,$(PRD_TAG)); \
	if [ $$falta = 1 ]; then \
		echo "✗ PRD cannot start yet. Run first, in this order:"; \
		echo "      make build-stg      builds the images"; \
		echo "      make run-stg        starts STG"; \
		echo "      make test-stg       validates STG and promotes the images to PRD"; \
		echo "      make stop-stg stop-infra   (optional) frees the memory of STG: PRD does not need it running"; \
		echo "      make run-prd"; \
		echo "  Without STG:  make build-prd (builds only the PRD images)  or  make pull-prd (pulls them from the registry), then make run-prd"; \
		exit 1; \
	fi; \
	echo "  ✓ $(PRD_TAG) images present"

run-prd: require-prd cluster-addons ## [PRD] Starts Production (needs the images: make build-stg run-stg test-stg, or make build-prd / pull-prd)
	@for ns in $(NAMESPACE_STG) $(NAMESPACE_OBS); do \
		if $(KUBECTL) get pods -n $$ns --no-headers 2>/dev/null | grep -q .; then \
			echo "! Namespace $$ns has pods using memory that PRD does not need: make stop-stg stop-infra"; \
		fi; \
	done
	@echo "===== [PRD] Ingress controller ====="
	@$(enable_ingress)
	@echo "===== [PRD] TLS certificate ($(PRD_HOST)) ====="
	@mkdir -p $(CERT_DIR)
	@if [ ! -f $(CERT_DIR)/tls.crt ]; then \
		openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
			-keyout $(CERT_DIR)/tls.key -out $(CERT_DIR)/tls.crt \
			-subj "/CN=$(PRD_HOST)" -addext "subjectAltName=DNS:$(PRD_HOST),IP:127.0.0.1" 2>/dev/null; \
		chmod 600 $(CERT_DIR)/tls.key; \
		echo "  created in $(CERT_DIR)"; \
	fi
	@$(call ns_gone,$(NAMESPACE_PRD))
	@$(KUBECTL) create namespace $(NAMESPACE_PRD) --dry-run=client -o yaml | $(KUBECTL) apply -f - >/dev/null
	@$(KUBECTL) create secret tls $(TLS_SECRET) -n $(NAMESPACE_PRD) \
		--cert=$(CERT_DIR)/tls.crt --key=$(CERT_DIR)/tls.key \
		--dry-run=client -o yaml | $(KUBECTL) apply -f -
	@echo "===== [PRD] Loading the images into the cluster ($(CLUSTER)) ====="
	@$(call load_images,$(foreach s,$(SERVICES),$(IMAGE_REPO)/$(s):$(PRD_TAG)))
	@echo "===== [PRD] Start via Helm ====="
	@$(call helm_unstick,$(NAMESPACE_PRD))
	@$(set_dns); $(call progress,$(NAMESPACE_PRD),$(HELM_TIMEOUT)) $(HELM) upgrade --install $(RELEASE) ./helm "$${dns[@]}" \
		-n $(NAMESPACE_PRD) --create-namespace \
		-f ./helm/values-production.yaml \
		--set image.tag=$(PRD_TAG) \
		--set ingress.host=$(PRD_HOST) \
		--set ingress.className=$(INGRESS_CLASS) \
		--set ingress.controllerNamespace=$(INGRESS_NS) \
		--wait --timeout $(HELM_TIMEOUT) || { $(call helm_diag,$(NAMESPACE_PRD)); exit 1; }
ifeq ($(CLUSTER),kind)
	@echo "  (kind: the Ingress is only reachable with make forward-prd; HTTPS check skipped)"
else
	@echo "===== [PRD] Waiting for the Ingress to route to the services (up to 2 min) ====="
	@# O --wait só garante pods prontos; o Ingress controller demora uns segundos a receber os endpoints (503 até lá)
	@for i in $$(seq 1 60); do \
		ok=1; codes=""; \
		for p in /users /orders; do \
			code=$$(curl -sk -m 5 -o /dev/null -w '%{http_code}' --resolve $(PRD_HOST):443:127.0.0.1 https://$(PRD_HOST)$$p || true); \
			codes="$$codes $$p->$$code"; \
			case "$$code" in 401|200) ;; *) ok=0 ;; esac; \
		done; \
		[ $$((i % 5)) -ne 0 ] || echo "    $$(date +%H:%M:%S) waiting for the Ingress (attempt $$i of 60:$$codes)"; \
		if [ $$ok = 1 ]; then echo "  ✓ Ingress answering ($$codes )"; exit 0; fi; \
		sleep 2; \
	done; \
	echo "✗ The Ingress did not route to the services within 2 min (last:$$codes). Diagnostics:"; \
	$(KUBECTL) get endpoints,ingress -n $(NAMESPACE_PRD) || true; \
	$(KUBECTL) logs -n $(INGRESS_NS) -l name=nginx-ingress-microk8s --tail=30 || true; \
	exit 1
endif
	@$(MAKE) --no-print-directory status-prd info-prd
	@$(finish)

status-prd: kubeconfig ## [PRD] Workload state (Kubernetes health checks, HPA, Ingress)
	$(KUBECTL) get deploy,pods,hpa,pdb,ingress -n $(NAMESPACE_PRD)

info-prd: ## [PRD] Shows how to reach Production
	@echo ""
	@echo "===== [PRD] Production available at $(PRD_URL) ✅ ====="
	@echo "  BACKOFFICE     $(PRD_URL)/          $(DEMO_USERNAME) / $(DEMO_PASSWORD)"
	@echo "  API            $(PRD_URL)/users  ·  $(PRD_URL)/orders"
	@echo "  Token (login)  $(PRD_URL)$(TOKEN_PATH)"
	@echo ""
ifeq ($(CLUSTER),kind)
	@echo "  kind cluster: keep this running in another terminal   make forward-prd"
endif
ifneq ($(CLUSTER),kind)
	@echo "  From another computer on the network: https://$$(hostname -I | cut -d' ' -f1)/"
endif
	@echo "  Self-signed certificate: the browser shows a warning on the first visit."
	@echo "  How to use it: README, sections 4.3 and 6."
	@echo ""

forward-prd: ## [PRD] Opens HTTPS access to the Ingress (only needed with kind)
ifeq ($(CLUSTER),kind)
	@echo ""
	@echo "===== [PRD] HTTPS access active: $(PRD_URL)/ ====="
	@echo "  Ctrl+C to exit."
	@echo ""
	@$(call kill_ports,$(PRD_PORT)); \
	trap '$(call kill_ports,$(PRD_PORT))' EXIT INT TERM; \
	$(call forward,$(INGRESS_NS),ingress-nginx-controller,$(PRD_PORT),443) \
	wait
else
	@echo "Not needed with MicroK8s: the Ingress already answers at $(PRD_URL)/"
endif

stop-prd: ## [PRD] Removes the Production release (keeps namespace, images and infrastructure)
	@$(MAKE) --no-print-directory kubeconfig
	@if $(HELM) status $(RELEASE) -n $(NAMESPACE_PRD) >/dev/null 2>&1; then $(call progress,$(NAMESPACE_PRD),5m) $(HELM) uninstall $(RELEASE) -n $(NAMESPACE_PRD) --wait || true; else echo "  the application is not installed in $(NAMESPACE_PRD)"; fi
	@$(finish)

clean-prd: ## [PRD] Full PRD cleanup (as in the classes): release, namespace, orphan PVs, Ingress, TLS, images
	@echo "===== [CLEAN PRD] Stopping and removing the application (Helm) ====="
	@$(MAKE) --no-print-directory kubeconfig
	@if $(HELM) status $(RELEASE) -n $(NAMESPACE_PRD) >/dev/null 2>&1; then $(call progress,$(NAMESPACE_PRD),5m) $(HELM) uninstall $(RELEASE) -n $(NAMESPACE_PRD) --wait || true; else echo "  the application is not installed in $(NAMESPACE_PRD)"; fi
	@echo "===== [CLEAN PRD] Namespace $(NAMESPACE_PRD): pods, services, volumes (PVC), secrets, Ingress, HPA ====="
	-@$(call ns_delete,$(NAMESPACE_PRD))
	@echo "===== [CLEAN PRD] Orphan persistent volumes ====="
	-@$(call orphan_pvs,$(NAMESPACE_PRD))
	@echo "===== [CLEAN PRD] PRD images ($(PRD_TAG)) in the cluster and in Docker ====="
	-@$(call cluster_clean_images,$(IMAGE_REPO)/.*:$(PRD_TAG)$$)
	-@for img in $$($(DOCKER) images --format '{{.Repository}}:{{.Tag}}' | grep -E '^$(IMAGE_REPO)/.*:$(PRD_TAG)$$'); do \
		$(DOCKER) image rm -f $$img >/dev/null 2>&1 && echo "  removed from Docker: $$img" || true; \
	done
	$(docker_prune)
	@echo "===== [CLEAN PRD] TLS certificate created by run-prd ====="
	rm -rf $(CERT_DIR)
	@echo "===== [CLEAN PRD] Port-forwards ====="
	@$(call kill_ports,$(PRD_PORT))
	$(call k8s_state,$(NAMESPACE_PRD))
	@$(finish)

# ════════════════════════════════════════════════════════════════════
# GERAL
# ════════════════════════════════════════════════════════════════════

lint: ## Validates the Helm chart with the values of each environment
	$(HELM) lint ./helm
	$(HELM) lint ./helm -f ./helm/values-staging.yaml
	$(HELM) lint ./helm -f ./helm/values-production.yaml

zip: ## Creates ProjetoFinal.zip for delivery (only files in Git; ProjetoFinal/ folder at the root of the zip)
	@[ -z "$$(git status --porcelain)" ] || { echo "✗ There are uncommitted changes: the zip only takes what is in Git (git status)"; exit 1; }
	@rm -f ProjetoFinal.zip
	git archive --format=zip --prefix=ProjetoFinal/ -o ProjetoFinal.zip HEAD
	@echo "===== ProjetoFinal.zip created ✅  ($$(du -h ProjetoFinal.zip | cut -f1)), top level: ProjetoFinal/ ====="

clean: kubeconfig clean-prd clean-stg clean-infra clean-dev clean-sonar ## Cleans EVERYTHING: PRD, STG, cluster infrastructure, DEV and SonarQube
	@echo "===== [CLEAN K8S] Everything left in all namespaces (kubectl delete all --all --all-namespaces) ====="
	-$(delete_all)
	@echo "===== [CLEAN K8S] Cluster images no longer in use ====="
	-$(prune_images)
	@rm -f $(KUBECONFIG_FILE).tmp $(KUBECONFIG_FILE).err kubeconfig-*.yaml
	@$(call kill_ports,$(OBS_PORTS))
	@echo ""
	@echo "===== [CLEAN] Everything removed ✅ ====="
	@echo "  Cluster: Helm releases, namespaces $(NAMESPACE_PRD)/$(NAMESPACE_STG)/$(NAMESPACE_OBS),"
	@echo "           PVCs, Secrets, Ingress and Ingress controller, ClusterRole/Binding,"
	@echo "           project and third-party images, everything else in all namespaces"
	@echo "           (kubectl delete all --all --all-namespaces, including the Calico network in kube-system),"
	@echo "           unused images (ctr images prune --all) and installed add-ons (DNS, storage, metrics, Ingress)."
	@echo "           The next make run-stg / run-prd restores the cluster network (Calico) automatically."
	@echo "  Docker:  all containers stopped; images, volumes, networks and build cache removed"
	@echo "           (docker system prune -af --volumes, volume/network/builder prune)."
	@echo "  Local:   $(VENV_DIR), $(CERT_DIR), kubeconfig-*.yaml files, caches, *.db and port-forwards."
	@echo "  (The $(CLUSTER) cluster is still installed.)"
	@$(finish)
