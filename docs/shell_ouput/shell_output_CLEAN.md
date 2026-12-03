daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make clean
===== Started: 2026-12-03 11:32:01 · make clean =====
===== [CLEAN PRD] Stopping and removing the application (Helm) =====
  command: helm --kubeconfig kubeconfig-make.yaml uninstall projeto-final -n production --wait
These resources were kept due to the resource policy:
[PersistentVolumeClaim] postgres-orders-pvc

release "projeto-final" uninstalled
===== [CLEAN PRD] Namespace production: pods, services, volumes (PVC), secrets, Ingress, HPA =====
namespace "production" deleted
  waiting for namespace production to finish deleting (up to 2 min)
  command: microk8s kubectl wait --for=delete namespace/production --timeout=120s
    11:32:14 waiting (10 s, limit 120s)
namespace/production condition met
===== [CLEAN PRD] Orphan persistent volumes =====
===== [CLEAN PRD] PRD images (main) in the cluster and in Docker =====
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/service-orders:main
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/service-users:main
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/web:main
  removed from Docker: ghcr.io/kunami264/projeto-final-devops/service-orders:main
  removed from Docker: ghcr.io/kunami264/projeto-final-devops/service-users:main
  removed from Docker: ghcr.io/kunami264/projeto-final-devops/web:main
docker system prune -af --volumes
Deleted Containers:
4bee25784bf573ba635e77f4f9d69b5c4a15762293167e79ddec88378c2c531f

Deleted Networks:
projetofinal_sonar-network

Deleted Volumes:
06b295e1b1968f85979256b4c3fe493ca017ca4b9ee16e1b9b89b8dd6cb30fb4

Deleted Images:
untagged: sonarqube:26.9.0.129388-community
deleted: sha256:c0f1160bccfa435db4168c2d7df69af3c3ea7bfeb87395613014048fb33a68c1
deleted: sha256:e25587ab8a90d49692d43a088fefeb42e07ae922ab5f132f3a52e1f96545e1b7
deleted: sha256:eb21c097cab7f3d3e5b6e1a78535c2ab1424fc1b77d9aad045e0f0b87d221044
untagged: ghcr.io/kunami264/projeto-final-devops/service-orders:stg
deleted: sha256:d3fc7c6c18e829b6e2bcd0ab305aad39e7ff77ba060b747c8567b083d4df9a96
deleted: sha256:8fd67babfeac88cf3d683fd5ce1873d8fe91d90d75a8adbd27e9ec819ac72359
deleted: sha256:dcd25225f47de1562d04959bfa1332c68d2500ac59ede460fd5f9820d6f2c0a4
untagged: ghcr.io/kunami264/projeto-final-devops/web:stg
deleted: sha256:eea25060c8e1d696dd1e5a71aec74d94306fd0696661dcf0e97b212f4694bc35
deleted: sha256:f14ea98afa33e1b08cf27e95e6691c84b03e560b29b134ef7700d692f9b1c3ab
deleted: sha256:b3eb91f59a9ab702216112ba72930870b8731f4b9c65e4c1b66ace9add0978af
untagged: aquasec/trivy:0.76.1
deleted: sha256:790fd66d1697395d8693d1acaa1ea702406a20f109b6fc7bac8db623eca6c06c
deleted: sha256:fc223b6f033406fd0c5efe59b566295e90cff76ccd2af696bd0d66d53ad83a2d
deleted: sha256:50a0c4df556bfb26b78681b816f64a2bff6be9538e1db0e9d0663f32f9bea136
untagged: ghcr.io/kunami264/projeto-final-devops/service-users:stg
deleted: sha256:2669c1c2a6ed78961da12324885eb160590be4af65e71171acbdd20362b6076b
deleted: sha256:65f39cd40b9c8919b5b3594e7dc2952cd36aec09db60212ac24dafa98712328f
deleted: sha256:6ec494d142a313ab70c2d0114ccf1a7dd096e957665482964cd7d66d161866cd

Deleted build cache objects:
879caswrk79wfoso6xtaz61e4
jb4xhwn61s3vduactjertqgyt
kr0jb6cf0y8v6tvnosqk0qq8w
ktmgcp23q9x99vi49rhztcuwh
y2r04h60ph7bjsn756qv0zhvi
w1yk10adbvdopmmzz0bpls51x
ut3x2vuaa5c1pa4r38s8b6yh1
49ygyvlggf4rjant5ufsia0ms
n3r72stx015tk6hixuq2zic59
90k2sitg9v9h59d5ur24n154p
lvf4yvsyjm33c9wc7mwv2dhdv
r1mbcqm690pgqimnvy4ugjq98
29dda010t6bqoxc99bsm4e9jd
3ycjbjlqm2uomh0rvoh9j1ldg
as0rndjj51ayrm59qap6qbbs8
sj7r7qrxzjsk8t8bgjwwi2xu1
kfxwbrexqpr8w46q70mcbs47x
xt5m7ftbavf77i6vktc3qx943
qe4vuopk1qto3k6h55ozbvlx1
fykp6b43105ylk82ed5ncnsvo
r4fbwr1xddbcmjsutpnsnxq8v
vuvpdi4tkl6kc88nq2odjtmd5
j4nqnoa5lmfbxgyqi7knqqaf6
hw1ts6n36s7m3ugb3187igtcm
maynlbkkbyhifpoaz5qm2wuwf
pz6v96udmaoem1eu6v23kah2h
ozcxehatmuplp03gauoxz7fvt
oyin0kfyojuc81l5plmmdcmhl
wotnjg792jrxh4v8vdbr6eev3
26ak91m8rnzbgd21angg9zipx
svi2se06q87mgmv8sgmh3en5t
6usfy3gcp92xzf0s1f6wd2bgr
somot82aorn89w23x49gxdhrd
sti3zxlysgy1hawfhks1aqhti
wlaocgfjcng22mz1diwubjdlg
v4x88gdc8ndu66hjtcuh2yn78
thksjg35wcb1e92as6cx7uhxt
l7245ckk0f0w6c8ym2lh1fqeq
wliudjvjlq3el5apfvc8hqgz0
s1ogehhtd41zzk6reniyzo11h
78lqkd293n7ntw7fhfd1ku51g
4oatoiaryd9tl4mtttxh26yjk
lxviij82wq5ty0ifypku7mvxw
me30gzw959quh9ewp01qczx0e

Total reclaimed space: 2.202GB
docker network prune -f
docker builder prune -af
Total:  0B
===== [CLEAN PRD] TLS certificate created by run-prd =====
rm -rf .certs
===== [CLEAN PRD] Port-forwards =====
===== State after the cleanup =====
No resources found in production namespace.
  project images in the cluster: 3
docker system df
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          7         7         2.028GB   0B (0%)
Containers      7         7         106.5kB   0B (0%)
Local Volumes   8         4         2.359GB   2.296GB (97%)
Build Cache     0         0         0B        0B
===== [CLEAN STG] Stopping and removing the application (Helm) =====
  command: helm --kubeconfig kubeconfig-make.yaml uninstall projeto-final -n staging --wait
These resources were kept due to the resource policy:
[PersistentVolumeClaim] postgres-orders-pvc

release "projeto-final" uninstalled
===== [CLEAN STG] Namespace staging: pods, services, volumes (PVC), secrets, network policies =====
namespace "staging" deleted
  waiting for namespace staging to finish deleting (up to 2 min)
  command: microk8s kubectl wait --for=delete namespace/staging --timeout=120s
    11:32:28 waiting (10 s, limit 120s)
    11:32:38 waiting (20 s, limit 120s)
    11:32:48 waiting (30 s, limit 120s)
    11:32:59 waiting (40 s, limit 120s)
    11:33:08 waiting (50 s, limit 120s)
    11:33:18 waiting (60 s, limit 120s)
    11:33:28 waiting (70 s, limit 120s)
    11:33:38 waiting (80 s, limit 120s)
namespace/staging condition met
===== [CLEAN STG] Orphan persistent volumes =====
===== [CLEAN STG] Project images in the cluster (all tags) =====
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/service-orders:stg
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/service-users:stg
  removed from the cluster: ghcr.io/kunami264/projeto-final-devops/web:stg
===== [CLEAN STG] Docker: images built for STG, stopped containers, networks and build cache =====
docker system prune -af --volumes
Total reclaimed space: 0B
docker network prune -f
docker builder prune -af
Total:  0B
===== [CLEAN STG] Port-forwards =====
===== State after the cleanup =====
No resources found in staging namespace.
  project images in the cluster: 0
docker system df
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          7         7         2.028GB   0B (0%)
Containers      7         7         106.5kB   0B (0%)
Local Volumes   8         4         2.359GB   2.296GB (97%)
Build Cache     0         0         0B        0B
===== [CLEAN K8S] Namespace observability (PVCs included) and Keycloak from previous versions =====
namespace "observability" deleted
  waiting for namespace observability to finish deleting (up to 2 min)
  command: microk8s kubectl wait --for=delete namespace/observability --timeout=120s
    11:33:52 waiting (10 s, limit 120s)
namespace/observability condition met
===== [CLEAN K8S] Prometheus cluster resources =====
microk8s kubectl delete clusterrolebinding prometheus-scraper --ignore-not-found
clusterrolebinding.rbac.authorization.k8s.io "prometheus-scraper" deleted
microk8s kubectl delete clusterrole prometheus-scraper --ignore-not-found
clusterrole.rbac.authorization.k8s.io "prometheus-scraper" deleted
===== [CLEAN K8S] Ingress controller =====
true
===== [CLEAN K8S] Third-party images loaded in the cluster =====
  removed docker.io/grafana/grafana:11.3.0
  removed docker.io/grafana/grafana@sha256:a0f881232a6fb71a0554a47d0fe2203b6888fe77f4cefb7ea62bed7eb54e13c3
  removed docker.io/library/busybox:1.28.4
  removed docker.io/library/busybox:1.36
  removed docker.io/library/busybox@sha256:141c253bc4c3fd0a201d32dc1f493bcf3fff003b6df416dea4f41046e0f37d47
  removed docker.io/library/busybox@sha256:73aaf090f3d85aa34ee199857f03fa3a95c8ede2ffd4cc2cdb5b94e566b11662
  removed docker.io/library/postgres:16-alpine
  removed docker.io/library/postgres@sha256:f2f98726820d0342055351c6e9d36e705f5bfffb3dd53ff556325114b08afb6d
  removed docker.io/prom/prometheus:v2.55.1
  removed docker.io/prom/prometheus@sha256:2659f4c2ebb718e7695cb9b25ffa7d6be64db013daba13e05c875451cf51b0d3
  removed registry.k8s.io/ingress-nginx/controller:v1.13.8
  removed registry.k8s.io/ingress-nginx/controller@sha256:0e7fad5de70f55c7f5fb61858be5ba6794d61091ad0874e963a61851e43edf99
===== [CLEAN K8S] Add-ons installed by the project (Ingress, metrics, storage, DNS) =====
KUBECTL="microk8s kubectl" DOCKER="docker" bash scripts/microk8s.sh remove-addons
  removing: ingress
  removing: metrics
  removing: storage
  removing: dns
===== [CLEAN DEV] Docker Compose: containers, volumes, images and orphans =====
docker compose -f docker-compose.yml down -v --rmi all --remove-orphans
[+] down 18/18
 ✔ Container projetofinal-grafana-1         Removed                                                                                                                                            0.2s
 ✔ Container projetofinal-web-1             Removed                                                                                                                                            0.2s
 ✔ Container projetofinal-prometheus-1      Removed                                                                                                                                            0.1s
 ✔ Container projetofinal-service-orders-1  Removed                                                                                                                                            0.4s
 ✔ Container projetofinal-service-users-1   Removed                                                                                                                                            0.5s
 ✔ Container projetofinal-postgres-orders-1 Removed                                                                                                                                            0.1s
 ✔ Container projetofinal-jaeger-1          Removed                                                                                                                                            0.1s
 ✔ Image postgres:16-alpine                 Removed                                                                                                                                            0.5s
 ✔ Image grafana/grafana:11.3.0             Removed                                                                                                                                            0.3s
 ✔ Image projetofinal-web:latest            Removed                                                                                                                                            0.5s
 ✔ Image jaegertracing/all-in-one:1.60      Removed                                                                                                                                            0.5s
 ✔ Image prom/prometheus:v2.55.1            Removed                                                                                                                                            0.5s
 ✔ Image projetofinal-service-users:latest  Removed                                                                                                                                            0.5s
 ✔ Image projetofinal-service-orders:latest Removed                                                                                                                                            0.5s
 ✔ Volume projetofinal_grafana-data         Removed                                                                                                                                            0.0s
 ✔ Volume projetofinal_prometheus-data      Removed                                                                                                                                            0.0s
 ✔ Volume projetofinal_postgres-orders-data Removed                                                                                                                                            0.0s
 ✔ Network projetofinal_app-network         Removed                                                                                                                                            0.1s
docker compose -p projeto-final-devops down -v --rmi all --remove-orphans
WARN[0000] Warning: No resource found to remove for project "projeto-final-devops". 
===== [CLEAN DEV] Stopping all containers =====
docker stop $(docker ps -qa) 2>/dev/null || true
===== [CLEAN DEV] Docker: images, containers, volumes, networks and build cache =====
docker system prune -af --volumes
Total reclaimed space: 0B
docker volume prune -af
Deleted Volumes:
trivy-cache
projetofinal_sonarqube-data
projetofinal_sonarqube-extensions
projetofinal_sonarqube-logs

Total reclaimed space: 2.296GB
docker network prune -f
docker builder prune -af
Total:  0B
===== [CLEAN DEV] Virtual environment and temporary files =====
rm -rf .venv venv .pytest_cache .coverage htmlcov
find . -type d \( -name "__pycache__" -o -name ".pytest_cache" \) -prune -exec rm -rf {} +
find . -type f \( -name "*.pyc" -o -name "*.pid" -o -name "*.log" -o -name "*.db" \) -not -path "./.git/*" -delete
===== [CLEAN DEV] Docker disk usage after the cleanup =====
docker system df
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          0         0         0B        0B
Containers      0         0         0B        0B
Local Volumes   0         0         0B        0B
Build Cache     0         0         0B        0B
docker compose --profile sonar rm -fsv sonarqube
No stopped containers
for v in sonarqube-data sonarqube-extensions sonarqube-logs; do \
        docker volume ls -q --filter label=com.docker.compose.volume=$v | xargs -r docker volume rm; \
done
docker image ls -q sonarqube | xargs -r docker image rm
rm -rf .scannerwork
===== [CLEAN K8S] Everything left in all namespaces (kubectl delete all --all --all-namespaces) =====
KUBECTL="microk8s kubectl" DOCKER="docker" bash scripts/microk8s.sh wipe
  command: microk8s kubectl delete all --all --all-namespaces
pod "calico-kube-controllers-6d7fffdff7-n45rb" deleted from kube-system namespace
pod "calico-node-7dgsp" deleted from kube-system namespace
pod "coredns-7c847584cb-zb8tt" deleted from kube-system namespace
service "kubernetes" deleted from default namespace
daemonset.apps "calico-node" deleted from kube-system namespace
deployment.apps "calico-kube-controllers" deleted from kube-system namespace
replicaset.apps "calico-kube-controllers-6d7fffdff7" deleted from kube-system namespace
No resources found
===== [CLEAN K8S] Cluster images no longer in use =====
KUBECTL="microk8s kubectl" DOCKER="docker" bash scripts/microk8s.sh prune
  command: ctr images prune --all (up to 1 min)
make: [Makefile:893: clean] Error 1 (ignorado)

===== [CLEAN] Everything removed ✅ =====
  Cluster: Helm releases, namespaces production/staging/observability,
           PVCs, Secrets, Ingress and Ingress controller, ClusterRole/Binding,
           project and third-party images, everything else in all namespaces
           (kubectl delete all --all --all-namespaces, including the Calico network in kube-system),
           unused images (ctr images prune --all) and installed add-ons (DNS, storage, metrics, Ingress).
           The next make run-stg / run-prd restores the cluster network (Calico) automatically.
  Docker:  all containers stopped; images, volumes, networks and build cache removed
           (docker system prune -af --volumes, volume/network/builder prune).
  Local:   .venv, .certs, kubeconfig-*.yaml files, caches, *.db and port-forwards.
  (The microk8s cluster is still installed.)
===== Finished: 2026-12-03 11:34:51 · total time 2 min 50 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ 