daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make run-prd
===== Started: 2026-12-03 11:21:54 · make run-prd =====
===== [PRD] Requirements =====
  ✓ main images present
===== [K8S] Cluster add-ons (DNS, storage and metrics) =====
  (seconds if already installed; the first time, or after make clean, the cluster downloads
   their images, so it depends on the network)
  MicroK8s has just started: checking the network and DNS from scratch
  ✓ node reporting (1 s)
  ✓ network renewed (1 s)
  ✓ cluster network (Calico) (0 s)
  ✓ DNS (CoreDNS) (0 s)
  ✓ storage (hostpath) (0 s)
  … metrics (metrics-server): starting in the background; only the HPA uses it (not waited for)
! Namespace staging has pods using memory that PRD does not need: make stop-stg stop-infra
! Namespace observability has pods using memory that PRD does not need: make stop-stg stop-infra
===== [PRD] Ingress controller =====
    11:22:13 waiting: Ingress controller (10 s, limit 600 s)
  ✓ Ingress controller (18 s)
===== [PRD] TLS certificate (projeto-final.localhost) =====
  created in .certs
secret/projeto-final-tls created
===== [PRD] Loading the images into the cluster (microk8s) =====
  3 images; unchanged images are skipped
  (1/3) service-users:main — same image as service-users:stg: tagged in the cluster, no copy
  (2/3) service-orders:main — same image as service-orders:stg: tagged in the cluster, no copy
  (3/3) web:main — same image as web:stg: tagged in the cluster, no copy
===== [PRD] Start via Helm =====
  (the kubelet has no cluster DNS set: the pods get it directly, 10.152.183.10)
  command: helm --kubeconfig kubeconfig-make.yaml upgrade --install projeto-final ./helm --set dns.nameserver=10.152.183.10 -n production --create-namespace -f ./helm/values-production.yaml --set image.tag=main --set ingress.host=projeto-final.localhost --set ingress.className=projeto-final --set ingress.controllerNamespace=ingress --wait --timeout 10m
Release "projeto-final" does not exist. Installing it now.
    11:22:32 waiting (10 s, limit 10m) · not ready yet: postgres-orders-5bf486bc7f-6mltz=Running service-orders-669766bf69-7q5p7=Init:0/1 service-users-6fddcb88f6-26xlk=Init:0/1
    11:22:42 waiting (20 s, limit 10m) · not ready yet: service-orders-669766bf69-7q5p7=Init:0/1 service-users-6fddcb88f6-26xlk=Init:0/1
NAME: projeto-final
LAST DEPLOYED: Thu Dec  3 11:22:22 2026
NAMESPACE: production
STATUS: deployed
REVISION: 1
DESCRIPTION: Install complete
TEST SUITE: None
===== [PRD] Waiting for the Ingress to route to the services (up to 2 min) =====
  ✓ Ingress answering ( /users->401 /orders->401 )
microk8s kubectl get deploy,pods,hpa,pdb,ingress -n production
NAME                              READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/postgres-orders   1/1     1            1           32s
deployment.apps/service-orders    1/1     1            1           32s
deployment.apps/service-users     1/1     1            1           32s
deployment.apps/web               1/1     1            1           32s

NAME                                   READY   STATUS    RESTARTS   AGE
pod/postgres-orders-5bf486bc7f-6mltz   1/1     Running   0          32s
pod/service-orders-669766bf69-7q5p7    1/1     Running   0          32s
pod/service-users-6fddcb88f6-26xlk     1/1     Running   0          32s
pod/web-65857f9858-xfprs               1/1     Running   0          32s

NAME                                                 REFERENCE                   TARGETS              MINPODS   MAXPODS   REPLICAS   AGE
horizontalpodautoscaler.autoscaling/service-orders   Deployment/service-orders   cpu: <unknown>/70%   1         3         1          32s
horizontalpodautoscaler.autoscaling/service-users    Deployment/service-users    cpu: <unknown>/70%   1         3         1          32s

NAME                                            MIN AVAILABLE   MAX UNAVAILABLE   ALLOWED DISRUPTIONS   AGE
poddisruptionbudget.policy/service-orders-pdb   1               N/A               0                     32s
poddisruptionbudget.policy/service-users-pdb    1               N/A               0                     32s

NAME                                      CLASS           HOSTS                     ADDRESS   PORTS     AGE
ingress.networking.k8s.io/projeto-final   projeto-final   projeto-final.localhost             80, 443   32s

===== [PRD] Production available at https://projeto-final.localhost ✅ =====
  BACKOFFICE     https://projeto-final.localhost/          admin / admin
  API            https://projeto-final.localhost/users  ·  https://projeto-final.localhost/orders
  Token (login)  https://projeto-final.localhost/auth/token

  From another computer on the network: https://10.211.55.4/
  Self-signed certificate: the browser shows a warning on the first visit.
  How to use it: README, sections 4.3 and 6.

===== Finished: 2026-12-03 11:22:54 · total time 1 min 0 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ 
