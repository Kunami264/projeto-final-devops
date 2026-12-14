# Customer and Order Management Platform

A customer and order management solution built on microservices, with continuous delivery across three environments (DEV, STG and PRD), centralised authentication and built-in monitoring.

This document describes the solution and how to install, use and maintain it in each environment.

- [1. Solution overview](#1-solution-overview)
- [2. Architecture](#2-architecture)
- [3. Prerequisites and permissions](#3-prerequisites-and-permissions)
- [4. Installation and execution](#4-installation-and-execution)
- [5. Access and credentials](#5-access-and-credentials)
- [6. Using the management site](#6-using-the-management-site)
- [7. Monitoring](#7-monitoring)
- [8. Stopping and cleaning up](#8-stopping-and-cleaning-up)
- [9. Troubleshooting](#9-troubleshooting)
- [10. Technical reference](#10-technical-reference)
- [11. Considerations for real production use](#11-considerations-for-real-production-use)

---

## 1. Solution overview

The platform is intended for organisations that need to keep a record of their customers and orders. It provides:

- a **management site** (back office), where staff create, view, edit and delete customers and orders;
- a **REST API**, with JSON responses, for integration with other applications (online shop, mobile app).

### Benefits

| Benefit | How it is achieved |
|---|---|
| Fast, controlled deliveries | Every change is scanned, tested and released automatically in the order DEV → STG → PRD. With the pipeline, the version that reaches production is exactly the one validated in STG |
| Availability and scalability | In production, each service starts with one replica (it fits in a small VM) and the two APIs scale automatically with the load, up to 6 replicas |
| Data protection | Production has a single entry point, over HTTPS, and every operation requires authentication and the right permission |
| Early problem detection | Vulnerability scans of the code, the dependencies and the images before each delivery; real-time metrics and alerts in DEV and STG; request tracing between services in DEV |
| Reproducibility | Each environment is created with two commands and fully removed with one |

### Environments

| Environment | Platform | Purpose |
|---|---|---|
| **DEV** | Docker Compose | Development, unit tests and code vulnerability tests |
| **STG** | Kubernetes (MicroK8s), `staging` namespace | Validation: integration and smoke tests, with monitoring (Prometheus and Grafana). Approved images can be promoted to PRD without a new build |
| **PRD** | Kubernetes (MicroK8s), `production` namespace | Live operation, over HTTPS. It starts on its own: only the application and the Ingress, with neither STG nor monitoring in the cluster |

---

## 2. Architecture

![Architecture (HLD) — PRD](docs/20261110-HLDProjetoFinal-DevOps.drawio.png)

The main HLD shows the **production environment (PRD)** from the customer's point of view, in five numbered steps:

1. The customer opens `https://10.211.55.4` (the VM's IP) in the browser, or `https://projeto-final.localhost` inside the VM itself, and enters through port **443** (HTTPS), the only open one. Port 80 only redirects to 443. Neither address needs DNS or changes to `/etc/hosts`.
2. The NGINX Ingress terminates HTTPS and forwards the request to the right service: the site (`/`), the customers API (`/users`) or the orders API (`/orders`).
3. At login (`/auth/token`), the customers API checks the username and password and returns an access token (JWT).
4. Each API validates the token before responding. The orders API checks the customer with the customers API.
5. The data is stored in PostgreSQL, on a persistent volume.

The APIs and the database have no port open to the outside, and the NetworkPolicies only allow the connections shown in the diagram. Each environment has its own HLD, all in the format used in class (M2-11): the Ubuntu server, the network drawn as a pipe with its subnet, the containers or pods attached to the network, the port labels (VM : target), the NAT and the *Network Info* panel. DEV ports are in yellow, STG ports in blue and PRD ports in red, and the numbers 1 to 5 mark the steps of the path on each component.

**DEV — Docker Compose** (accessed through `localhost`; `app-network` `172.30.10.0/24`, SonarQube on `sonar-network` `172.30.20.0/24`):

![DEV HLD](docs/20261110-HLDProjetoFinal-DevOps-DEV.drawio.png)

**STG — Kubernetes (MicroK8s)** (accessible only inside the VM, through port-forwards on `127.0.0.1`):

![STG HLD](docs/20261110-HLDProjetoFinal-DevOps-STG.drawio.png)

Everything runs on one Ubuntu 24.04 VM (`10.211.55.4`). The `.drawio.png` files are both the image and the editable diagram (they open directly in draw.io). The implementation process, the design decisions and the tools and libraries used are described in [`docs/passo-8.md`](docs/passo-8.md) (in Portuguese).

| Component | Role |
|---|---|
| **web** | Management site, served by nginx |
| **service-users** | Customers API (FastAPI); also handles login and issues the JWT tokens |
| **service-orders** | Orders API (FastAPI); validates each customer with `service-users` |
| **PostgreSQL** | Database, with persistent storage |
| **Prometheus** | Metrics collection (DEV and STG) |
| **Grafana** | Dashboards and alerts (DEV and STG) |
| **Jaeger** | Distributed tracing (OpenTelemetry), DEV only |
| **SonarQube** | Vulnerability and quality analysis of the Python code (local server in Docker) |
| **pip-audit** and **Trivy** | Vulnerability scans of the Python dependencies and the Docker images |

In the cluster, the monitoring tools live in the `observability` namespace and only monitor STG: PRD has no observability (neither metrics nor tracing).

---

## 3. Prerequisites and permissions

The solution has been validated on Ubuntu 22.04, 24.04 and 26.04 (section 3.1). Before the first `make build-dev`, the following command checks the machine and, for each failure, points to the section that fixes it:

```bash
make check
```

### 3.1 Machine

| Resource | Minimum | Notes |
|---|---|---|
| Memory | 8 GB (with PRD alone, the 8 GB test machine used about 1.6 GB) | Each environment starts on its own and none needs another one running. The builds and the unit and security tests only need Docker, with no environment running |
| CPU | 4 cores | It works with 2 cores, more slowly |
| Free disk space | 30 GB | Docker images, cluster images and volumes |
| Architecture | x86_64 or arm64 | The images used exist for both architectures. It works in a VM (for example VirtualBox or Parallels with Ubuntu 24.04) or on a physical PC; nested virtualisation is not needed. `make check` shows the architecture and the type of virtualisation |
| Clock | Synchronised (NTP) | A wrong time invalidates the cluster and application tokens: `sudo timedatectl set-ntp true` |
| Network | Internet access | Download of images (Docker Hub, quay.io, registry.k8s.io, GHCR) and of the Trivy vulnerability database |

The project is developed on ARM, and STG and PRD have been tested on that architecture on Ubuntu 22.04 (MicroK8s 1.30), 24.04 (1.33 and 1.35) and 26.04 (1.36, with `sudo-rs`): build, start, test, stop and restart the cluster, reboot the machine and clean up. The `.github/workflows/e2e-x86.yml` workflow confirms that it also runs on x86_64: on a clean Ubuntu 24.04 machine, with a user in the `docker` and `microk8s` groups and **without `sudo`**, except for `microk8s start` and `microk8s stop`, it starts and validates STG, stops the cluster, starts PRD, runs `make clean` and starts PRD again.

### 3.2 Software

These are prerequisites: the project uses them but neither installs nor updates them (`make check` confirms that they exist). Each one is installed as its vendor describes, which may change between versions; the commands below are the Ubuntu ones at the time of writing.

```bash
sudo apt update && sudo apt install -y make git curl openssl psmisc python3 python3-venv
```

| Software | Used for | Installation |
|---|---|---|
| Docker Engine and Compose v2 | DEV, image builds, SonarQube and Trivy | <https://docs.docker.com/engine/install/ubuntu/> (includes `docker-compose-plugin`) |
| MicroK8s | STG and PRD | <https://microk8s.io/docs/getting-started> (on Ubuntu: `sudo snap install microk8s --classic`; see 3.4) |
| Helm | Installing the application in the cluster | <https://helm.sh/docs/intro/install/> (on Ubuntu: `sudo snap install helm --classic`) |
| Python 3.12 or later, with `venv` (STG and PRD also work with the 3.10 of Ubuntu 22.04) | Tests and scripts (`.venv` virtual environment) | `python3` and `python3-venv` (command above) |
| `make`, `git`, `curl`, `openssl`, `fuser` | Project commands, TLS certificate and port-forwards | Command above (`fuser` is in the `psmisc` package) |

Trivy does not need to be installed: it runs in a container (`aquasec/trivy`). pip-audit and `pysonar` are installed in `.venv`.

### 3.3 User permissions

| Permission | What for | How to get it |
|---|---|---|
| Docker access | All `make` commands use `docker` directly | `sudo usermod -aG docker $USER` and start a new session (or `newgrp docker`) |
| MicroK8s access | All STG and PRD `make` commands | `sudo usermod -aG microk8s $USER` and start a new session (or `newgrp microk8s`) |
| Administrator | Installing the software (3.2 and 3.4) and adding the user to the two groups. After that, only to start and stop MicroK8s (3.5) | A user with `sudo`, or the administrator runs `sudo microk8s start` whenever MicroK8s is stopped |
| Free ports | Access to the services | DEV: 8000–8002, 3000, 9090, 16686, 4317 and 9500 (SonarQube). STG: 8100–8102. Cluster tools: 3100 and 9190. PRD: 80 and 443 |

`make check` confirms these permissions before the first build.

### 3.4 MicroK8s (once only)

MicroK8s is a prerequisite, like Docker: the project uses it but neither installs nor updates it. Install it as the vendor describes, which may change between versions: [MicroK8s documentation](https://microk8s.io/docs/getting-started). On Ubuntu, at the time of writing:

```bash
sudo snap install microk8s --classic
```

```bash
sudo usermod -aG microk8s $USER
```

Start a new session (or run `newgrp microk8s`) for the group to take effect.

Inside the cluster, DNS, storage and metrics are applied by `make run-stg` and `make run-prd`, and the Ingress by `make run-prd`, from the manifests that ship with MicroK8s (and the project's own Ingress). They do not change the machine, and `make clean` removes them. No addon needs to be enabled.

### 3.5 Use of `sudo`: only to start and stop MicroK8s

The project commands run as a normal user, who only needs the `docker` and `microk8s` groups, and install nothing on the machine:

- **Cluster:** `microk8s enable`, `disable` and `ctr` ask for `sudo` internally, so they are not used. `scripts/microk8s.sh` applies with `kubectl` the manifests that ship with MicroK8s (DNS, storage and metrics) and the project's Ingress (`k8s/ingress/`), and loads the images through the containerd socket.
- **PRD address:** `projeto-final.localhost` always points to the machine itself, and from outside the IP is used. There is no need to change `/etc/hosts`.
- **Starting and stopping MicroK8s:** Ubuntu only lets the administrator do this. MicroK8s starts with the machine, so it is normally already running. If it is stopped, the `make` commands that use the cluster (`run-stg`, `run-prd`, `clean`, etc.) start it with MicroK8s's own command, after showing the command and explaining why; `sudo` asks for the user's password:

  ```text
  ===== [K8S] 11:00:30 MicroK8s is stopped: starting it (usually 1-2 min) =====
    Ubuntu only lets administrators start and stop MicroK8s, so this step uses sudo.
    command: sudo microk8s start
    sudo will ask for the password of ubuntu:
  ```

  `make stop-cluster` does the same with `sudo microk8s stop`, keeping the data. If the user cannot use `sudo` (or there is no terminal), `make` stops and shows the command for the administrator to run; after that, just repeat the `make` command.

On systems without MicroK8s (macOS or Windows), the solution also runs on a [kind](https://kind.sigs.k8s.io/) cluster, created with `kind create cluster --name dev`. The `Makefile` automatically detects the available cluster and the commands are the same. The differences are in how PRD is accessed (section 4.3) and in starting and stopping the cluster, which with kind only needs Docker, without `sudo`.

Getting the project:

```bash
git clone git@github.com:Kunami264/projeto-final-devops.git
```

```bash
cd projeto-final-devops
```

---

## 4. Installation and execution

Every operation is done through `make`. The messages from `make` and the scripts are in English, without accents, so that they read well in any terminal. Long-running commands show the start date and time right away and, on the last line, the end time and the total duration; while waiting, they show the time, the elapsed time and the limit. Each environment follows the same sequence and starts on its own, with no other environment running:

```text
DEV:  make build-dev → make run-dev → make test-dev
STG:  make build-stg → make run-stg → make test-stg
PRD:  make run-prd   (requires a validated STG: build-stg → run-stg → test-stg; alternatives: make build-prd or make pull-prd)
```

The builds (`build-*`) and the security tests (`make security`: pip-audit, Trivy and SonarQube) only use Docker: they need neither the cluster nor any running environment. The security tests are separate from the unit tests (`make test-dev`) and the integration tests (`make test-stg`), and each tool writes its own report (section 10.2). To take exactly the images validated in STG to PRD, `make test-stg` promotes them (`stg` → `main`, without a new build) and replaces `make build-prd`; before `make run-prd`, `make stop-stg stop-infra` frees the memory used by STG.

The full list of commands is shown by `make help`.

### 4.1 DEV

| Step | Command | Result |
|---|---|---|
| 1. Build | `make build-dev` | Creates the Python virtual environment (`.venv`) and builds the Docker images |
| 2. Start | `make run-dev` | Starts all the services and shows the addresses and credentials |
| 3. Unit tests | `make test-dev` | Runs the unit tests of both services. They do not need the environment to be running |
| 4. Security tests | `make security` | pip-audit, Trivy and SonarQube, with one report per tool in `tests/security/reports/` (section 10.2). They only need Docker; to save memory, the environment can be stopped first with `make stop-dev` |
| 5. Demo (optional) | `make demo-dev` | Logs in and creates, edits and deletes a customer and an order |
| 6. Stop | `make stop-dev` | Stops the services, SonarQube included, keeping the data |

Once started, the management site is available at <http://localhost:8000>.

### 4.2 STG

STG is the validation environment. Images approved here can go to PRD without a new build.

| Step | Command | Result |
|---|---|---|
| 1. Build | `make build-stg` | Builds the three images in parallel, with the production dependencies (Docker only, no cluster), and installs the test modules in `.venv`. If DEV is running, it suggests `make stop-dev`, so that the two environments do not compete for memory |
| 2. Start | `make run-stg` | Starts MicroK8s if it is stopped, prepares the cluster (DNS, storage and metrics), installs the STG monitoring, loads the images into the cluster (only the ones that changed) and installs the application |
| 3. Validation | `make test-stg` | Runs the integration and smoke tests against the cluster. If they pass, promotes the images to PRD (`stg` → `main`, without a new build). `make integration-stg` runs only the tests |
| 4. Stop | `make stop-stg stop-infra` | Removes the STG application and monitoring, to free memory before PRD |
| 5. Demo (optional) | `make demo-stg` | Creates, edits and deletes a customer and an order |

STG is not exposed outside the cluster. Access is through a port-forward, kept running in a terminal:

```bash
make forward-stg
```

The management site is then available at <http://localhost:8100>.

### 4.3 PRD

PRD starts on its own: the cluster holds only the application (`production`), the Ingress controller (`ingress`) and the MicroK8s components (`kube-system`). The `staging` and `observability` namespaces are not needed; if they exist, `make run-prd` warns and suggests `make stop-stg stop-infra`. PRD has no observability: distributed tracing (OpenTelemetry) exists only in DEV, and metrics (Prometheus and Grafana) only in DEV and STG.

| Step | Command | Result |
|---|---|---|
| 1. Images | `make build-stg run-stg test-stg` | Recommended path: PRD receives the images validated in STG. Then `make stop-stg stop-infra` frees the memory: STG does not need to keep running. Alternatives: `make build-prd` (builds only the PRD images) or `make pull-prd` (downloads them from GHCR) |
| 2. Publishing (optional) | `make push-prd` | Publishes the images to the registry (GHCR), for another machine to download |
| 3. Start | `make run-prd` | First checks the images: if any are missing, it stops right away and lists the commands to run, in order. Then it starts MicroK8s if it is stopped, prepares the cluster (Ingress included), generates the TLS certificate, loads the images and starts the application over HTTPS. Images promoted from STG are already in the cluster: they only get the `main` tag, without another copy |
| 4. Check | `make status-prd` | Shows the replicas, the health checks, the autoscaling and the Ingress |

On the cluster machine, the site answers at `projeto-final.localhost`; from another computer on the network, at the machine's IP (`make run-prd` shows it).

The management site is available at <https://projeto-final.localhost/>. HTTP requests are redirected to HTTPS. The generated certificate is self-signed, so the browser shows a warning on the first visit.

On a kind cluster, the entry point does not take the machine's port 443: keep `make forward-prd` running and use <https://projeto-final.localhost:8443/>.

Availability in production is ensured by the Kubernetes health checks (readiness and liveness) and by autoscaling.

**Start-up time.** The first time takes the longest: the cluster downloads the images of its components (network, DNS, storage, metrics and Ingress), which depends on the network, and each project image is copied from Docker to the cluster, which depends on the disk. After that:

- an image that is already in the cluster, unchanged, is not copied again (`already in the cluster, unchanged`);
- the images promoted from STG to PRD are the same ones: they only get the `main` tag in the cluster, without a copy (`same image as …: tagged in the cluster, no copy`);
- `metrics-server`, which only serves the HPA, starts in the background: `make` does not wait for it. Until it is ready, `make status-prd` shows the HPA with `cpu: <unknown>` and 1 replica, which is normal.

**Replicas in PRD.** Without load, **1 pod of each** runs: `web`, `service-users`, `service-orders` and `postgres-orders`, as in the HLD (`×1`). The two APIs autoscale (HPA) up to 6 replicas (`×1–6` in the HLD; the initial limit was 3, but it was not enough in the load tests): they only scale up when the average CPU stays above 70% of the request for 2 minutes, and start scaling down five minutes after the load ends, until they are back to 1. The site and the database always have 1 replica.

```text
production   postgres-orders-…   1/1   Running
production   service-orders-…    1/1   Running
production   service-users-…     1/1   Running
production   web-…               1/1   Running
```

In an earlier version, a 2nd `service-orders` replica could appear without load. While starting, the service briefly uses more than 80% of the requested CPU, and the HPA scaled up immediately. Now the HPA only scales up if the load lasts 2 minutes, so it ignores the start-up. It also now uses CPU only, because the memory of a Python service does not go down when replicas are added. `make status-prd` shows the replicas and the state of the HPA.

---

## 5. Access and credentials

Whenever a login is requested: username **`admin`**, password **`admin`**.

| | DEV | STG | PRD |
|---|---|---|---|
| **Precondition** | `make run-dev` | `make forward-stg` (site) and `make forward-infra` (tools) | — |
| **Management site** | <http://localhost:8000> | <http://localhost:8100> | <https://projeto-final.localhost/> or `https://<machine IP>/` |
| **Grafana** | <http://localhost:3000> | <http://localhost:3100> | — (no observability in PRD) |
| **Prometheus** | <http://localhost:9090> | <http://localhost:9190> | — (no observability in PRD) |
| **Jaeger** | <http://localhost:16686> | — (tracing in DEV only) | — |
| **SonarQube** | <http://localhost:9500> (`make sonar-up`) | — | — |

- The management site, the APIs, Grafana and SonarQube require authentication. SonarQube is started by `make security` and stopped at the end of the analysis, to free memory; to open its dashboard: `make sonar-up`. It uses the username **`admin`** with the password **`ProjetoFinal.2026`**, set on the first run. Prometheus and Jaeger have no login screen.
- In the cluster, the monitoring tools (STG only) are not exposed to the outside; the only way in is `make forward-infra`.
- These are demonstration credentials and must be changed before any use with real data (section 11).

---

## 6. Using the management site

The site works the same way in all three environments; only the address differs (section 5). Its interface is in Portuguese, so the labels below are shown as they appear on screen, with the translation in brackets.

### 6.1 Login

Enter the username and password and select **Entrar** (Log in). The session lasts while the page is open; closing or reloading the page ends it.

### 6.2 Customers

On the **Clientes** (Customers) tab:

| Operation | Steps |
|---|---|
| Create | Select **Novo cliente** (New customer), fill in *Nome* (Name) and *Email*, then **Guardar** (Save) |
| Edit | Select **Editar** (Edit) on the customer's row, change the data, then **Guardar** |
| Delete | Select **Apagar** (Delete) on the customer's row and confirm |

Two customers cannot have the same email address.

### 6.3 Orders

On the **Encomendas** (Orders) tab:

| Operation | Steps |
|---|---|
| Create | Select **Nova encomenda** (New order), choose the *Cliente* (Customer), fill in *Artigo* (Item) and *Quantidade* (Quantity), then **Guardar** |
| Edit | Select **Editar** on the order's row, change the item or the quantity, then **Guardar** |
| Delete | Select **Apagar** on the order's row and confirm |

At least one customer must exist before an order can be created. The customer of an order cannot be changed after it is created.

### 6.4 Data persistence

Customers and orders are stored in a PostgreSQL database with persistent storage, so they survive service restarts and application updates.

- Each environment has its own database. Data created in DEV exists neither in STG nor in PRD, which guarantees that tests never affect production data.
- `make stop-dev`, `make stop-stg`, `make stop-prd` and `make stop-cluster` keep the data.
- Only the cleanup deletes the data: the `make clean...` commands and the automatic cleanup at the end of the pipeline (section 10.3). On the next start, three sample customers are created again.

### 6.5 Access account

The customers registered on the site are the organisation's customers. The site and the APIs are accessed with a single account, set by configuration (by default **`admin`** / **`admin`**):

| Environment | Where to change it |
|---|---|
| DEV | `docker-compose.yml`: `AUTH_ADMIN_USERNAME` and `AUTH_ADMIN_PASSWORD` of `service-users` |
| STG / PRD | `helm/values-staging.yaml` / `helm/values-production.yaml`: `auth.adminUsername` and `auth.adminPassword` (in the pipeline, GitHub secrets) |

Login returns a JWT token valid for 30 minutes (`auth.tokenTtlSeconds`), signed with `auth.jwtSecret`; when it expires, the site asks for a new login.

---

## 7. Monitoring

Monitoring exists in DEV and STG; PRD has no observability. To have data to look at, first use the site or run `make demo-dev` (or `make demo-stg`) a few times.

| Tool | Steps | Information available |
|---|---|---|
| **Grafana** | *Dashboards* → *service-users / service-orders — visão geral* (overview) | Requests per second, error rate, response times (median and 95th percentile) and requests per operation. *Alerting* → *Alert rules* has three alerts: high error rate, slow responses and service unavailable |
| **Prometheus** | *Status* → *Targets* | State of the metrics collection; both services should show as `UP` |
| **Jaeger** (DEV) | Select the `service-orders` service and *Find Traces* | The path of each request between the two services, with the duration of each step and any errors |

Example Prometheus query:

```text
sum(rate(http_requests_total[5m])) by (service)
```

---

## 8. Stopping and cleaning up

| Command | Effect |
|---|---|
| `make stop-dev`, `make stop-stg`, `make stop-prd` | Stops the environment, keeping the data and the images |
| `make clean-dev` | Full Docker cleanup: `docker compose down -v --rmi all --remove-orphans`, stops all containers, `docker system prune -af --volumes`, `volume prune`, `network prune` and `builder prune`; also removes `.venv` and the temporary files and shows `docker system df`. **Deletes the data** |
| `make clean-stg` | Removes the application, the `staging` namespace and all the project images (in the cluster and in Docker). **Deletes the data** |
| `make clean-prd` | Removes the application, the `production` namespace (with the TLS Secret) and the certificate generated in `.certs`. **Deletes the data** |
| `make stop-infra` | Removes the STG monitoring (Prometheus and Grafana), to free memory |
| `make stop-cluster` | Stops MicroK8s and frees all its memory, keeping the data. `make run-stg` / `make run-prd` start it again. Both use `sudo` (section 3.5) |
| `make clean-infra` | Removes the STG monitoring, the Ingress controller, the Prometheus cluster RBAC, the third-party images loaded into the cluster and the components the project installed in the cluster (metrics, storage and DNS) |
| `make sonar-down` | Stops SonarQube, keeping the analyses |
| `make clean-sonar` | Removes SonarQube: container, volumes (analyses) and image |
| `make clean` | Runs all the cleanups above, deletes whatever is left in all namespaces (`kubectl delete all --all --all-namespaces`, including `kube-system`) and the unused cluster images (`ctr images prune --all`), and removes the cluster access files (`kubeconfig-*.yaml`) and the active port-forwards |

After `make clean`, no project resource is left in the cluster or on the machine; only the installed MicroK8s remains. `delete all` also deletes the cluster network (Calico), which ships with MicroK8s and which MicroK8s does not recreate on its own. The next `make run-stg` or `make run-prd` detects that it is missing and restores it from MicroK8s itself (`microk8s kubectl apply -f /var/snap/microk8s/current/args/cni-network/cni.yaml`), and reinstalls DNS, storage, metrics and the Ingress. After the cleanup, the only resource left in the cluster is the `kubernetes` service, which Kubernetes itself always recreates. If MicroK8s is stopped, `make clean` starts it first; if it cannot, it fails right away without deleting anything. On a kind cluster (local tests), `delete all` skips the cluster's own namespaces, because the kind network does not restore itself. **Warning:** `make clean-dev` (included in `make clean`) stops and removes all Docker containers, images and volumes on the machine, not just the ones from this project. On a kind cluster, the cluster node is preserved.

In the pipeline, `make clean` runs automatically once PRD has been deployed and checked (section 10.3).

**Delivery:** `make zip` creates `ProjetoFinal.zip` from Git (`git archive`), with the `ProjetoFinal/` folder at the root and without local files (`.venv`, certificates, reports, computer folders). All changes must be committed.

---

## 9. Troubleshooting

| Message | Cause | Solution |
|---|---|---|
| `MicroK8s is stopped: starting it` and a password prompt | MicroK8s is stopped and only the administrator can start it (section 3.5) | Enter the user's password: `make` runs `sudo microk8s start` and continues |
| `Could not run: sudo microk8s start` | The user cannot use `sudo`, the password was wrong, or there is no terminal (pipeline) | Run `sudo microk8s start` in a terminal (or ask the administrator) and repeat the `make` command |
| `MicroK8s is not installed` | The MicroK8s prerequisite is missing | Install it (section 3.4, with the vendor's documentation) |
| `Ports 80/443 are already used by another Ingress controller` | The cluster has another Ingress (for example the Traefik from the `ingress` addon of MicroK8s 1.36) | PRD brings its own Ingress and needs the ports. The administrator disables the other one (`microk8s disable ingress`, which asks for the password) |
| `PRD cannot start yet` when running `make run-prd` | The PRD images are missing | Run the commands shown, in order: `make build-stg`, `make run-stg`, `make test-stg` (or `make build-prd` / `make pull-prd`) |
| `kubernetes cluster unreachable` when using `helm` directly | Helm does not know which cluster to use | Run `make kubeconfig` and add `--kubeconfig kubeconfig-make.yaml` to the command. The `make` commands do this automatically |
| `UPGRADE FAILED: "projeto-final" has no deployed releases` | A previous installation was interrupted | `make run-stg`, `make run-prd` and the pipeline remove the incomplete installation automatically |
| `SonarQube rejected the credentials` | The SonarQube password was changed by hand in the dashboard | `make security SONAR_PASSWORD=<current password>`, or `make clean-sonar` to recreate the server |
| `Connection refused` in the first tests of `make test-stg` | The local port-forward port opened before the tunnel to the pod was responding | Fixed: before the first test, `tests/conftest.py` waits (up to 120 s) for the site and the APIs to answer over HTTP, and the addresses use `127.0.0.1`. If the time runs out, the message names the missing service: check the pods with `kubectl get pods -n staging` |
| `the kubelet has no cluster DNS set` | A `microk8s disable dns` (used by earlier versions of `make clean`) removed the DNS from the kubelet | Solved automatically: `make` and the pipeline set the DNS directly in the pods. To restore it in the kubelet, the administrator runs `microk8s enable dns` once |
| `permission denied ... docker.sock` | The user is not in the `docker` group | `sudo usermod -aG docker $USER` and start a new session (section 3.3) |
| `ensurepip is not available` when creating `.venv` | The Python `venv` module is missing | `sudo apt install python3-venv` |
| The machine runs out of memory | Several environments at the same time (DEV, STG, monitoring, SonarQube) | No environment needs another one running: `make stop-dev` before STG, `make stop-stg stop-infra` before PRD; `make security` stops SonarQube at the end. 8 GB is recommended |
| `forbidden: unable to create new content in namespace ... because it is being terminated` | An earlier cleanup left the namespace half deleted (for example, without a cluster network, the pods and volumes do not terminate) | Solved automatically: before installing, `make run-stg` and `make run-prd` wait for the namespace to disappear and, if it gets stuck, force the removal of the pods and volumes |
| `[sudo] password for ...` | `make` is about to start or stop MicroK8s; the lines above it show the command (`sudo microk8s start` or `stop`) and explain why | Enter the user's password. It does not appear when MicroK8s is already running |
| `waiting: Kubernetes controllers` for several minutes, right after starting MicroK8s | On a slow machine, the Kubernetes controllers take a while to work again after starting | Normal: `make` waits for them (up to 600 s) before renewing the network, and shows the progress |
| `still copying (... this step is limited by the disk speed)` for several minutes | First copy of an image to the cluster on a slow disk (for example, a VirtualBox virtual disk) | It only happens on the first copy of each image: later ones are skipped. In VirtualBox, enabling *Use Host I/O Cache* on the disk controller may help |
| `cpu: <unknown>/70%` in the HPA | `metrics-server` is still starting (`make` does not wait for it) | Normal: the HPA keeps 1 replica and starts measuring when `metrics-server` is ready |
| `plugin type="calico" failed (add): ... connection is unauthorized: Unauthorized` and pods stuck in `ContainerCreating` | The token used by the cluster network (Calico) has expired: MicroK8s installed long ago, VM restored from a snapshot or wrong clock | Solved automatically: `make run-stg` detects the error, restarts `calico-node` (which generates a new token) and continues. `make run-prd` does the same |
| `... not ready after 600 s` while preparing the cluster | The network, DNS or storage does not start (not enough resources, or no Internet access to download the images) | The command shows the node state, the pods and the `kube-system` events. Check the machine's time (`timedatectl`); `microk8s inspect` generates the full report |
| `is not in the microk8s group` | The user is not in the `microk8s` group | `sudo usermod -aG microk8s $USER` and start a new session (section 3.3) |

---

## 10. Technical reference

### 10.1 Python dependencies per environment

| File | Environment | Contents |
|---|---|---|
| `requirements-prd.txt` | STG and PRD | Runtime dependencies only. This is what is installed in the STG and PRD Docker images, without OpenTelemetry |
| `service-*/requirements-tracing.txt` | DEV | OpenTelemetry. Installed only in the DEV images (`docker-compose.yml` builds with `INSTALL_TRACING=true`) |
| `requirements-stg.txt` | STG | Test and analysis modules (`pytest`, `httpx`, `pysonar`, `pip-audit`) for the integration, smoke and vulnerability tests |
| `requirements-dev.txt` | DEV | Combines the ones above |

Each service has its own `requirements-prd.txt` and `requirements-tracing.txt` (installed by its `Dockerfile`) and `requirements-dev.txt`. The images are based on Alpine (`python:3.12-alpine3.24`), with no known vulnerabilities, and `pip` is removed after the dependencies are installed. The virtual environment is created with `python -m venv .venv` by `build-dev` and `build-stg`.

The images are built with the production dependencies, in `build-stg` or `build-prd`, with Docker only. The test modules stay in `.venv`, outside the image. If the tests pass, `test-stg` promotes the same image (`stg` → `main`) to PRD; `run-prd` loads it into the cluster and starts it.

### 10.2 Tests

| Type | Environment | Location | No. |
|---|---|---|---|
| Unit | DEV | `service-users/tests` | 27 |
| Unit | DEV | `service-orders/tests` | 19 |
| Integration | STG | `tests/integration` | 12 |
| Smoke | STG | `tests/smoke` | 3 |
| Vulnerabilities (pip-audit and Trivy) | `make security` (Docker only) and pipeline | `tests/security` | 8 |
| **Total** | | | **69** |

The vulnerability tests do not need the environment to be running: they analyse the code, the dependencies and the images. No vulnerability is ignored (the project has no `.trivyignore`), and any HIGH or CRITICAL vulnerability makes the command fail.

| Command | Tools | Included in |
|---|---|---|
| `make security-pip-audit` | pip-audit on each service's Python dependencies | `make security` |
| `make security-trivy` | Trivy on the same dependencies, with the Trivy database | `make security` |
| `make sonar` | SonarQube on the Python code | `make security` |
| `make security-images` | Trivy on the built images (`stg` and `main`); skipped if there are no images yet | `make security` |
| `make security` | All of the above. It only needs Docker: neither an environment nor the cluster has to be running. It is separate from the unit tests (`make test-dev`) and the integration tests (`make test-stg`) | Pipeline |

`make security` deletes the previous reports, runs all the tools even if one fails, and ends with a summary (`✓`/`✗` per tool) and the list of reports. Each tool writes its own file in `tests/security/reports/`:

| Tool | Report |
|---|---|
| pip-audit | `pip-audit_<service>_<dependency file>.txt` |
| Trivy (dependencies) | `trivy_dependencies.txt` |
| Trivy (images) | `trivy_image_<image>.txt` |
| SonarQube | `sonarqube.txt` |

The current results and the vulnerabilities that were fixed are documented in [`tests/security/RESULTADOS.md`](tests/security/RESULTADOS.md) (in Portuguese): 0 vulnerabilities in the dependencies and images, and 0 SonarQube issues.

SonarQube runs in Docker (the `sonarqube` service of `docker-compose.yml`, in the `sonar` profile, which `make run-dev` does not start), with its memory limited to about 1.5 GB. It applies the **Security** quality gate, which fails on any security problem in the code, and is stopped at the end of the analysis. It does not run in STG, because the code is the same one already analysed in DEV and the server does not fit in memory next to the cluster. A line marked with `# NOSONAR` is excluded from the analysis, which applies only to the `--insecure` option of `scripts/demo.py` (the PRD self-signed certificate). `make sonar-up` opens the dashboard and `make clean-sonar` removes the server.

### 10.3 Continuous delivery pipeline

The pipeline (`.github/workflows/pipeline.yml`, GitHub Actions) promotes the code through the `dev`, `stg` and `main` branches. A push to `dev` is all it takes: if everything passes, the rest is automatic up to the PRD approval.

| Branch | Stages |
|---|---|
| `dev` | Vulnerability tests (pip-audit, Trivy and SonarQube; reports kept as an artifact) → image build and publishing → unit tests → deploy to DEV → **automatic promotion to `stg`** |
| `stg` | Vulnerability tests → build and publishing → integration tests → deploy to STG → integration and smoke tests against the cluster → PRD preparation (Ingress controller and TLS certificate) → **automatic promotion to `main`** |
| `main` | Vulnerability tests → promotion of the STG image (the one from the same commit), without a new build → **manual approval** → check of the prerequisites prepared in STG → deploy to PRD over HTTPS → health check → **automatic cleanup of all environments** |

The scans, the builds and the tests before each deploy run on GitHub's infrastructure. The deploys, the STG validation against the cluster and the cleanup run on a self-hosted runner, installed on the machine that hosts Docker and MicroK8s. The images are published to the GitHub Container Registry.

**Automatic promotion.** At the end of `dev` and `stg`, `scripts/promote-branch.sh` takes the validated commit to the next branch and starts its pipeline. It only uses the pipeline's own `GITHUB_TOKEN`, with no extra tokens.

- If a stage fails, the promotion does not run and the following branches do not change.
- `main` only moves forward to the exact commit that passed in STG. If it has commits that are not in `stg`, or if `dev` and `stg` conflict, the pipeline stops and says what to do.
- There is no need to push to `stg` or `main`. If that is done at the same time as the push to `dev`, `main` may run before STG finishes: in that case it fails because it cannot find the image, and must be re-run at the end.
- The self-hosted runner must be online: without it, the deploys (and the promotion) stay queued.

**Automatic cleanup.** Once PRD is deployed and its health checks pass, the pipeline runs `make clean` on the runner (`.github/workflows/cleanup.yml`). It removes DEV, STG and PRD, **including the PRD data**, so the machine is empty after each full delivery.

- If the PRD deploy or its health checks fail, the cleanup does not run, and PRD stays as it is for diagnosis.
- Nothing is cleaned before the PRD approval: a PRD that is already running stays up until a new one is approved.
- To keep PRD up and choose when to clean, add *Required reviewers* to the `production-postdeploy` environment (*Settings → Environments*): the cleanup then waits for approval.
- Do not approve PRD while a newer commit is still going through `dev` or `stg`: the cleanup would also remove what STG has prepared for it.
- It can also be started by hand, in *Actions → Limpeza dos ambientes → Run workflow*, by typing `limpar`.
- To bring PRD back after a cleanup: `make build-prd` (or `make pull-prd`, after `docker login ghcr.io`), then `make run-prd`.

#### Setting up the self-hosted runner (once per machine)

The runner only needs the `docker` and `microk8s` groups: no pipeline step uses `sudo`, as long as MicroK8s is running.

1. Install the runner ([GitHub instructions](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/adding-self-hosted-runners)) with the same user that belongs to the `docker` and `microk8s` groups (section 3.3).
2. Keep MicroK8s running (it starts with the machine). The pipeline has no terminal to ask for the password: if it finds MicroK8s stopped, it fails and shows `sudo microk8s start`.
3. In the repository (*Settings → Environments*), create the `dev`, `staging`, `production` (with manual approval) and `production-postdeploy` (cleanup) environments, with these secrets:

   | Environment | Secrets | What for |
   |---|---|---|
   | `staging` | `GHCR_PULL_TOKEN_STG`, `AUTH_JWT_SECRET_STG`, `AUTH_ADMIN_PASSWORD_STG`, `GRAFANA_ADMIN_PASSWORD_STG` | Downloading the images from GHCR (token with `read:packages`), application authentication and the Grafana password |
   | `production` | `GHCR_PULL_TOKEN_PRD`, `AUTH_JWT_SECRET_PRD`, `AUTH_ADMIN_PASSWORD_PRD`, `POSTGRES_PASSWORD_PRD` | The first three are the same as in STG, for PRD; the last one is the database password |

   `POSTGRES_PASSWORD_PRD` may only contain letters, digits and `. _ ~ -` (for example, the output of `openssl rand -hex 24`). It can be created or changed when data already exists: on the next deploy, PostgreSQL restarts and uses the new password, with no data loss. Without this secret, PRD uses the example password from `helm/values-production.yaml` and the pipeline shows a warning.

   The `PRD_HOST` variable is optional (default `projeto-final.localhost`); any other name must be resolved by the network's DNS. The images are published to `ghcr.io/kunami264/projeto-final-devops`. In a fork, the owner `kunami264` must be replaced in `helm/values.yaml`, `helm/values-production.yaml`, the `--docker-username` in `pipeline.yml` and, for the `make` commands, in `IMAGE_REPO` (`make run-prd IMAGE_REPO=ghcr.io/<owner>/projeto-final-devops`).

### 10.4 API

Every request carries a token in the `Authorization: Bearer <token>` header. In DEV and STG, each service provides interactive documentation at `/docs` (for example, <http://localhost:8002/docs>); `make token-dev` returns a token to use on that page.

| Operation | Request | Permission | Response |
|---|---|---|---|
| Login | `POST /auth/token` `{username, password}` | — | 200 (`access_token`) / 401 |
| List customers | `GET /users` | `users:read` | 200 |
| Get customer | `GET /users/{id}` | `users:read` | 200 / 404 |
| Create customer | `POST /users` `{name, email}` | `users:write` | 201 / 409 / 422 |
| Edit customer | `PUT /users/{id}` `{name, email}` | `users:write` | 200 / 404 / 409 / 422 |
| Delete customer | `DELETE /users/{id}` | `users:write` | 204 / 404 |
| List orders | `GET /orders` | `orders:read` | 200 |
| Get order | `GET /orders/{id}` | `orders:read` | 200 / 404 |
| Create order | `POST /orders` `{user_id, item, quantity}` | `orders:write` | 200 / 404 / 422 |
| Edit order | `PUT /orders/{id}` `{item, quantity}` | `orders:write` | 200 / 404 / 422 |
| Delete order | `DELETE /orders/{id}` | `orders:write` | 204 / 404 |

Example in DEV (in PRD, the three addresses are replaced by `https://projeto-final.localhost`):

```bash
TOKEN=$(curl -sk -X POST http://localhost:8002/auth/token \
  -H "Content-Type: application/json" -d '{"username": "admin", "password": "admin"}' \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["access_token"])')
```

```bash
curl -sk -X POST http://localhost:8002/users -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"name": "Maria Sousa", "email": "maria.sousa@example.com"}'
```

```bash
curl -sk -X POST http://localhost:8001/orders -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"user_id": 1, "item": "Keyboard", "quantity": 2}'
```

### 10.5 Configuration

The `Makefile` variables can be set on the command line, without changing the file:

| Variable | Default | Example |
|---|---|---|
| `PYTHON` | `python3.12`, if present; otherwise `python3` | `make build-dev PYTHON=python3.13` |
| `PRD_HOST` | `projeto-final.localhost` | `make run-prd PRD_HOST=orders.company.com` (the name must exist in the network's DNS) |
| `INGRESS_CLASS`, `INGRESS_NS` | `projeto-final`, `ingress` (MicroK8s) | For another Ingress controller |

### 10.6 Repository structure

```text
├── .github/workflows/      pipeline.yml (CI/CD) · e2e-x86.yml (x86_64 test) · cleanup.yml (automatic cleanup after PRD, or manual)
├── web/                    management site: static/ · nginx.conf.template · Dockerfile
├── service-users/          app/ · tests/ · Dockerfile · requirements-prd.txt · requirements-tracing.txt · requirements-dev.txt
├── service-orders/         app/ · tests/ · Dockerfile · requirements-prd.txt · requirements-tracing.txt · requirements-dev.txt
├── tests/                  integration/ · smoke/ · security/ (vulnerabilities and RESULTADOS.md)
├── helm/                   single chart · values-staging.yaml · values-production.yaml
├── k8s/                    observability/ (STG Prometheus and Grafana) · ingress/ (PRD NGINX Ingress, pinned version)
├── scripts/                microk8s.sh (prepares and cleans the cluster; only start and stop use sudo) · progress.sh (progress while waiting) · promote-branch.sh (automatic promotion between branches, in the pipeline)
│                           build-images.sh (parallel build) · trivy-db.sh (Trivy database, in the pipeline)
│                           demo.py · get_token.py
├── docs/                   passo-8.md · HLDs of PRD (20261110-HLDProjetoFinal-DevOps.drawio.png), DEV and STG
│   ├── Fotos/              screenshots of each step of the execution
│   └── shell_ouput/        command logs for DEV, STG, PRD and cleanup (from an earlier version, which still used sudo)
├── docker-compose.yml      DEV environment · SonarQube (sonar profile)
├── sonar-project.properties  SonarQube analysis configuration
├── requirements-prd.txt    runtime dependencies
├── requirements-stg.txt    test and analysis modules
├── requirements-dev.txt    all of the above
├── Makefile                entry point
└── README.md               installation, use and maintenance
```

---

## 11. Considerations for real production use

The configuration as delivered is meant for demonstration and assessment. Before using it with real data, it is recommended to address:

- **Credentials** — replace the demonstration credentials (`admin` / `admin`) of the site and Grafana, and the example secrets in `helm/values-*.yaml` (`auth.jwtSecret`, `auth.adminPassword`, `postgres.credentials.password`). In the pipeline, these values come from the `AUTH_JWT_SECRET_STG/PRD`, `AUTH_ADMIN_PASSWORD_STG/PRD` and `POSTGRES_PASSWORD_PRD` secrets of the GitHub environments.
- **Automatic cleanup** — remove the `cleanup` job from `pipeline.yml`: it deletes PRD and its data after each delivery, which only makes sense in a demonstration.
- **Certificate** — replace the self-signed certificate with one issued by a certificate authority; the chart supports cert-manager (`ingress.tls.certManager` in `helm/values-production.yaml`).
- **Accounts and roles** — the platform has a single account (set by configuration), with read and write permission. For several people with different roles, the accounts would move to the database (with hashed passwords) or to a dedicated identity server (for example Keycloak), at the cost of more resources.
- **Ingress** — the NGINX Ingress version is pinned in `k8s/ingress/ingress-nginx.yaml` and does not update itself. The *ingress-nginx* project stopped being maintained in March 2026: in real production, migrate to a supported controller.
- **Login** — add rate limiting to `/auth/token` (for example in the Ingress) against brute-force attacks.
- **Infrastructure** — the cluster has a single node; real high availability requires several nodes and database backups.
