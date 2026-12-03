daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make build-stg
===== Started: 2026-12-03 11:19:06 · make build-stg =====
===== [PYTHON] Creating the virtual environment in .venv =====
/usr/bin/python3.12 -m venv --clear .venv
.venv/bin/python -m pip install --quiet --upgrade pip
===== [PYTHON] Installing requirements-stg.txt =====
.venv/bin/python -m pip install --quiet -r requirements-stg.txt
===== [STG] Building ghcr.io/kunami264/projeto-final-devops/{service-users,service-orders,web}:stg =====
  11:19:11 building in parallel: service-users service-orders web (tag stg)
    11:19:21 still building: service-users service-orders (10 s)
  ✓ service-users:stg
  ✓ service-orders:stg
  ✓ web:stg
  ✓ images built in 19 s
helm lint ./helm -f ./helm/values-staging.yaml
==> Linting ./helm
[INFO] Chart.yaml: icon is recommended

1 chart(s) linted, 0 chart(s) failed
===== [STG] Build done ✅  (next: make run-stg) =====
===== Finished: 2026-12-03 11:19:31 · total time 0 min 24 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make run-stg
===== Started: 2026-12-03 11:19:36 · make run-stg =====
===== [K8S] Cluster add-ons (DNS, storage and metrics) =====
  (seconds if already installed; the first time, or after make clean, the cluster downloads
   their images, so it depends on the network)
  MicroK8s has just started: checking the network and DNS from scratch
  ✓ node reporting (1 s)
  network (Calico): missing (make clean); restoring it. The first time it downloads its images
    11:19:50 waiting: cluster network (Calico) (10 s, limit 600 s)
    11:20:02 waiting: cluster network (Calico) (22 s, limit 600 s)
  ✓ cluster network (Calico) (24 s)
  DNS (CoreDNS): installing (kubectl apply)
  storage (hostpath): installing (kubectl apply)
  metrics (metrics-server): installing (kubectl apply)
  ✓ DNS (CoreDNS) (1 s)
  ✓ storage (hostpath) (0 s)
  … metrics (metrics-server): starting in the background; only the HPA uses it (not waited for)
===== [K8S] Observability (namespace observability) =====
namespace/observability created
networkpolicy.networking.k8s.io/default-deny-all created
networkpolicy.networking.k8s.io/allow-dns created
networkpolicy.networking.k8s.io/allow-prometheus-scrape-egress created
networkpolicy.networking.k8s.io/allow-prometheus-ingress-from-grafana created
networkpolicy.networking.k8s.io/allow-grafana-egress-to-prometheus created
serviceaccount/prometheus created
clusterrole.rbac.authorization.k8s.io/prometheus-scraper created
clusterrolebinding.rbac.authorization.k8s.io/prometheus-scraper created
configmap/prometheus-config created
deployment.apps/prometheus created
persistentvolumeclaim/prometheus-pvc created
service/prometheus created
secret/grafana-admin created
configmap/grafana-datasources created
configmap/grafana-dashboard-provider created
configmap/grafana-dashboard-services created
configmap/grafana-alerting created
persistentvolumeclaim/grafana-pvc created
deployment.apps/grafana created
service/grafana created
  (the kubelet has no cluster DNS set: the pods get it directly, 10.152.183.10)
===== [K8S] Waiting for them to be ready (up to 5 min each; the first time downloads the images) =====
microk8s kubectl rollout status deployment/prometheus -n observability --timeout=300s
Waiting for deployment "prometheus" rollout to finish: 0 of 1 updated replicas are available...
deployment "prometheus" successfully rolled out
microk8s kubectl rollout status deployment/grafana -n observability --timeout=300s
Waiting for deployment "grafana" rollout to finish: 0 of 1 updated replicas are available...
deployment "grafana" successfully rolled out
===== [STG] Loading the images into the cluster (microk8s) =====
  3 images; unchanged images are skipped
  (1/3) service-users:stg — 45 MB, copying to the cluster (11:20:39)
        ✓ 1 s
  (2/3) service-orders:stg — 45 MB, copying to the cluster (11:20:40)
        ✓ 1 s
  (3/3) web:stg — 27 MB, copying to the cluster (11:20:41)
        ✓ 1 s
===== [STG] Deploy via Helm =====
  (the kubelet has no cluster DNS set: the pods get it directly, 10.152.183.10)
  command: helm --kubeconfig kubeconfig-make.yaml upgrade --install projeto-final ./helm --set dns.nameserver=10.152.183.10 -n staging --create-namespace -f ./helm/values-staging.yaml --set image.tag=stg --wait --timeout 10m
Release "projeto-final" does not exist. Installing it now.
    11:20:53 waiting (10 s, limit 10m) · not ready yet: postgres-orders-5bf486bc7f-q694f=ContainerCreating service-orders-6cf4d74fc-stcrk=Init:0/1 service-users-f4588667-7zdc9=Init:0/1
    11:21:03 waiting (20 s, limit 10m) · not ready yet: service-orders-6cf4d74fc-stcrk=Init:0/1 service-users-f4588667-7zdc9=Init:0/1
    11:21:13 waiting (30 s, limit 10m) · not ready yet: service-orders-6cf4d74fc-stcrk=Running service-users-f4588667-7zdc9=Running
NAME: projeto-final
LAST DEPLOYED: Thu Dec  3 11:20:43 2026
NAMESPACE: staging
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
microk8s kubectl get pods,svc -n staging
NAME                                   READY   STATUS    RESTARTS   AGE
pod/postgres-orders-5bf486bc7f-q694f   1/1     Running   0          31s
pod/service-orders-6cf4d74fc-stcrk     1/1     Running   0          31s
pod/service-users-f4588667-7zdc9       1/1     Running   0          31s
pod/web-5b668f7775-mdzc4               1/1     Running   0          31s

NAME                      TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)    AGE
service/postgres-orders   ClusterIP   10.152.183.18    <none>        5432/TCP   31s
service/service-orders    ClusterIP   10.152.183.26    <none>        8001/TCP   31s
service/service-users     ClusterIP   10.152.183.137   <none>        8002/TCP   31s
service/web               ClusterIP   10.152.183.170   <none>        8080/TCP   31s

===== [STG] Staging ready ✅ =====
  Validate it (integration + smoke)         make test-stg
  Create/edit/delete users and orders       make demo-stg
  Backoffice and APIs (port-forward)        make forward-stg
  Grafana / Prometheus                      make forward-infra

===== Finished: 2026-12-03 11:21:14 · total time 1 min 38 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make test-stg
===== Started: 2026-12-03 11:21:28 · make test-stg =====
===== [STG] Opening port-forwards and running the tests =====
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 15 items                                                                                                                                                                                

tests/integration/test_integration.py::test_login_with_wrong_password_is_rejected PASSED                                                                                                    [  6%]
tests/integration/test_integration.py::test_users_service_is_healthy PASSED                                                                                                                 [ 13%]
tests/integration/test_integration.py::test_orders_service_is_healthy PASSED                                                                                                                [ 20%]
tests/integration/test_integration.py::test_users_metrics_endpoint_is_exposed PASSED                                                                                                        [ 26%]
tests/integration/test_integration.py::test_orders_endpoint_requires_authentication PASSED                                                                                                  [ 33%]
tests/integration/test_integration.py::test_order_creation_calls_users_service_end_to_end PASSED                                                                                            [ 40%]
tests/integration/test_integration.py::test_order_creation_with_invalid_user_returns_404 PASSED                                                                                             [ 46%]
tests/integration/test_integration.py::test_create_edit_and_delete_user_and_order_end_to_end PASSED                                                                                         [ 53%]
tests/integration/test_integration.py::test_create_user_requires_authentication PASSED                                                                                                      [ 60%]
tests/integration/test_integration.py::test_backoffice_serves_the_application PASSED                                                                                                        [ 66%]
tests/integration/test_integration.py::test_backoffice_login_and_crud_through_its_own_address PASSED                                                                                        [ 73%]
tests/integration/test_integration.py::test_backoffice_only_proxies_the_login_endpoint PASSED                                                                                               [ 80%]
tests/smoke/test_smoke.py::test_users_service_responds PASSED                                                                                                                               [ 86%]
tests/smoke/test_smoke.py::test_orders_service_responds PASSED                                                                                                                              [ 93%]
tests/smoke/test_smoke.py::test_backoffice_responds PASSED                                                                                                                                  [100%]

======================================================================================= 15 passed in 0.24s ========================================================================================
===== [STG] ✅ Staging validated: promoting the images to PRD =====
===== [STG→PRD] Promoting the validated images (stg → main, no rebuild) =====
===== [STG] ✅ Images promoted. STG is no longer needed: make stop-stg stop-infra (frees memory), then make run-prd =====
===== Finished: 2026-12-03 11:21:30 · total time 0 min 2 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ 