daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make build-dev
===== Started: 2026-12-03 11:08:49 · make build-dev =====
===== [PYTHON] Creating the virtual environment in .venv =====
/usr/bin/python3.12 -m venv --clear .venv
.venv/bin/python -m pip install --quiet --upgrade pip
===== [PYTHON] Installing requirements-dev.txt =====
.venv/bin/python -m pip install --quiet -r requirements-dev.txt
===== [DEV] Building the images =====
docker compose build
[+] Building 25.0s (33/33) FINISHED                                                                                                                                                                
 => [internal] load local bake definitions                                                                                                                                                    0.0s
 => => reading from stdin 1.74kB                                                                                                                                                              0.0s
 => [service-users internal] load build definition from Dockerfile                                                                                                                            0.0s
 => => transferring dockerfile: 1.32kB                                                                                                                                                        0.0s
 => [web internal] load build definition from Dockerfile                                                                                                                                      0.0s
 => => transferring dockerfile: 505B                                                                                                                                                          0.0s
 => [service-orders internal] load build definition from Dockerfile                                                                                                                           0.0s
 => => transferring dockerfile: 1.32kB                                                                                                                                                        0.0s
 => [web internal] load metadata for docker.io/nginxinc/nginx-unprivileged:1.27-alpine                                                                                                        1.7s
 => [service-users internal] load metadata for docker.io/library/python:3.12-alpine3.24                                                                                                       1.7s
 => [web internal] load .dockerignore                                                                                                                                                         0.0s
 => => transferring context: 57B                                                                                                                                                              0.0s
 => [web 1/4] FROM docker.io/nginxinc/nginx-unprivileged:1.27-alpine@sha256:65e3e85dbaed8ba248841d9d58a899b6197106c23cb0ff1a132b7bfe0547e4c0                                                  1.3s
 => => resolve docker.io/nginxinc/nginx-unprivileged:1.27-alpine@sha256:65e3e85dbaed8ba248841d9d58a899b6197106c23cb0ff1a132b7bfe0547e4c0                                                      0.0s
 => => sha256:f23a1d1674912e005f43dd93ab9fdca5c6bcda76013afa034d523a769de5551e 16.03MB / 16.03MB                                                                                              0.7s
 => => sha256:edee89a8728beee0563123f811dd6596a07077f38b5bcd87791da05a7db60fde 1.40kB / 1.40kB                                                                                                0.4s
 => => sha256:0ab5686976ac25d8ac38b59e4690f7a99dce9b343865d7def137b65e662e8c23 1.21kB / 1.21kB                                                                                                0.5s
 => => sha256:04c5cf615192471cc36cb4405a2516eb6443c853c8179c9710575baa9acc39e7 404B / 404B                                                                                                    0.6s
 => => sha256:8d683a284cf1e30b36a23c1dd71f49365d1d6bc348b100e6a0d32683f649ccf9 957B / 957B                                                                                                    0.2s
 => => sha256:513bae533eb237e219e2d3412e0dbb9cd94c25b2b84530b5131fda9512c0e773 627B / 627B                                                                                                    0.2s
 => => sha256:d51f1218ef72c44a300c138c2a1de9a8461ee6063060c1f670f32546b39a3ce7 2.80kB / 2.80kB                                                                                                0.2s
 => => sha256:0a44daad67e98d09449e0547e0f72e69b317d0abe1e579a4f352307161ac8cc9 1.79MB / 1.79MB                                                                                                0.2s
 => => sha256:6e771e15690e2fabf2332d3a3b744495411d6e0b00b2aea64419b58b0066cf81 3.99MB / 3.99MB                                                                                                0.4s
 => => extracting sha256:6e771e15690e2fabf2332d3a3b744495411d6e0b00b2aea64419b58b0066cf81                                                                                                     0.0s
 => => extracting sha256:0a44daad67e98d09449e0547e0f72e69b317d0abe1e579a4f352307161ac8cc9                                                                                                     0.0s
 => => extracting sha256:d51f1218ef72c44a300c138c2a1de9a8461ee6063060c1f670f32546b39a3ce7                                                                                                     0.0s
 => => extracting sha256:513bae533eb237e219e2d3412e0dbb9cd94c25b2b84530b5131fda9512c0e773                                                                                                     0.0s
 => => extracting sha256:8d683a284cf1e30b36a23c1dd71f49365d1d6bc348b100e6a0d32683f649ccf9                                                                                                     0.0s
 => => extracting sha256:04c5cf615192471cc36cb4405a2516eb6443c853c8179c9710575baa9acc39e7                                                                                                     0.0s
 => => extracting sha256:0ab5686976ac25d8ac38b59e4690f7a99dce9b343865d7def137b65e662e8c23                                                                                                     0.0s
 => => extracting sha256:edee89a8728beee0563123f811dd6596a07077f38b5bcd87791da05a7db60fde                                                                                                     0.0s
 => => extracting sha256:f23a1d1674912e005f43dd93ab9fdca5c6bcda76013afa034d523a769de5551e                                                                                                     0.1s
 => [web internal] load build context                                                                                                                                                         0.0s
 => => transferring context: 41.59kB                                                                                                                                                          0.0s
 => [service-users internal] load .dockerignore                                                                                                                                               0.0s
 => => transferring context: 158B                                                                                                                                                             0.0s
 => [service-orders internal] load .dockerignore                                                                                                                                              0.0s
 => => transferring context: 158B                                                                                                                                                             0.0s
 => [service-orders 1/7] FROM docker.io/library/python:3.12-alpine3.24@sha256:c5ba3deef00c7758561a0f03c26f44f10589263d40e732b8748e0d1f38f6dd89                                                2.2s
 => => resolve docker.io/library/python:3.12-alpine3.24@sha256:c5ba3deef00c7758561a0f03c26f44f10589263d40e732b8748e0d1f38f6dd89                                                               0.0s
 => => sha256:8ab1992027dfd42035e1028c42f93c50180a2b01b89a2645899d7c9299fcdd5c 251B / 251B                                                                                                    0.2s
 => => sha256:9cee687b648e8e2f38b10079e58e752f383ebe19bea21c5a6657a29703a336f8 13.92MB / 13.92MB                                                                                              0.7s
 => => sha256:6d356b48c1c56cccd22e48f043c1e8ac8d79ef86f9e625b548c82014803b7830 415.54kB / 415.54kB                                                                                            0.7s
 => => sha256:b90627b8f4292fd3cb63f0f27f0b11c37f04ba88ef3b78d4948ea0ace18c85e9 4.19MB / 4.19MB                                                                                                1.0s
 => => extracting sha256:b90627b8f4292fd3cb63f0f27f0b11c37f04ba88ef3b78d4948ea0ace18c85e9                                                                                                     0.0s
 => => extracting sha256:6d356b48c1c56cccd22e48f043c1e8ac8d79ef86f9e625b548c82014803b7830                                                                                                     0.0s
 => => extracting sha256:9cee687b648e8e2f38b10079e58e752f383ebe19bea21c5a6657a29703a336f8                                                                                                     0.2s
 => => extracting sha256:8ab1992027dfd42035e1028c42f93c50180a2b01b89a2645899d7c9299fcdd5c                                                                                                     0.0s
 => [service-users internal] load build context                                                                                                                                               0.0s
 => => transferring context: 14.54kB                                                                                                                                                          0.0s
 => [service-orders internal] load build context                                                                                                                                              0.0s
 => => transferring context: 14.60kB                                                                                                                                                          0.0s
 => [web 2/4] RUN apk upgrade --no-cache                                                                                                                                                      3.8s
 => [service-users 2/7] WORKDIR /app                                                                                                                                                          0.1s
 => [service-orders 3/7] RUN apk upgrade --no-cache                                                                                                                                           2.9s
 => [web 3/4] COPY nginx.conf.template /etc/nginx/templates/default.conf.template                                                                                                             0.0s
 => [web 4/4] COPY static/ /usr/share/nginx/html/                                                                                                                                             0.0s
 => [web] exporting to image                                                                                                                                                                  0.5s
 => => exporting layers                                                                                                                                                                       0.3s
 => => exporting manifest sha256:bd33f393ae44d31dad44b2d1f0259b2f18e0419373f577f978ede7fcb908f19e                                                                                             0.0s
 => => exporting config sha256:b950a84298f14e503f180189495471c13582e709130d264d68716c838afa7441                                                                                               0.0s
 => => exporting attestation manifest sha256:f2d5a7e8468c76169738ab10731a4659ab19b1616b4e8d46ae71c22183f136f2                                                                                 0.0s
 => => exporting manifest list sha256:6a1986490db0547e1b169b00785717a179a06a75300e6e6aad276cfba7a2c2c5                                                                                        0.0s
 => => naming to docker.io/library/projetofinal-web:latest                                                                                                                                    0.0s
 => => unpacking to docker.io/library/projetofinal-web:latest                                                                                                                                 0.1s
 => [service-orders 4/7] COPY requirements-prd.txt requirements-tracing.txt ./                                                                                                                0.0s
 => [service-users 4/7] COPY requirements-prd.txt requirements-tracing.txt ./                                                                                                                 0.0s
 => [service-orders 5/7] RUN pip install --no-cache-dir -r requirements-prd.txt     && if [ "true" = "true" ]; then pip install --no-cache-dir -r requirements-tracing.txt; fi     && pip u  15.4s
 => [service-users 5/7] RUN pip install --no-cache-dir -r requirements-prd.txt     && if [ "true" = "true" ]; then pip install --no-cache-dir -r requirements-tracing.txt; fi     && pip un  15.4s
 => [web] resolving provenance for metadata file                                                                                                                                              0.0s
 => [service-orders 6/7] COPY app/ ./app/                                                                                                                                                     0.0s
 => [service-users 6/7] COPY app/ ./app/                                                                                                                                                      0.0s
 => [service-orders 7/7] RUN addgroup -g 1000 app &&     adduser -u 1000 -G app -H -D -s /sbin/nologin app &&     chown -R app:app /app                                                       0.1s
 => [service-users 7/7] RUN addgroup -g 1000 app &&     adduser -u 1000 -G app -H -D -s /sbin/nologin app &&     chown -R app:app /app                                                        0.1s
 => [service-users] exporting to image                                                                                                                                                        2.4s
 => => exporting layers                                                                                                                                                                       1.9s
 => => exporting manifest sha256:7bf90539feeddb3ea21bd7a557195ef433f6036fee2a6f5ca7855a77c710c70a                                                                                             0.0s
 => => exporting config sha256:16fdb7f44bb9837d2658bdd60df14a8fd3f4f033de897fccbde195d680406b37                                                                                               0.0s
 => => exporting attestation manifest sha256:14c64a37301e21d9b2f9398c30d568ce76653fa99a2f7362cf69aee8df3efb14                                                                                 0.0s
 => => exporting manifest list sha256:6756a559235f84114ec729d3af9f6538730af33d8482dd7777be5ec55c711619                                                                                        0.0s
 => => naming to docker.io/library/projetofinal-service-users:latest                                                                                                                          0.0s
 => => unpacking to docker.io/library/projetofinal-service-users:latest                                                                                                                       0.5s
 => [service-orders] exporting to image                                                                                                                                                       2.4s
 => => exporting layers                                                                                                                                                                       1.9s
 => => exporting manifest sha256:5e204da0416332ab456b0db46e7599d498102085978a472c30518e852e1e466b                                                                                             0.0s
 => => exporting config sha256:71121b742aa33630877f89203ae0a70d137ff761fb4328e739d2e857e38821d7                                                                                               0.0s
 => => exporting attestation manifest sha256:f3c7446b98d4729089fffcbb1637e2cfcb8f2de9bd42b613e6206ca8b33caf36                                                                                 0.0s
 => => exporting manifest list sha256:74e55c87dbb40d9202071a8e1a1302ffb3ddfa9bf5ebf4cbf0c933c2df76e449                                                                                        0.0s
 => => naming to docker.io/library/projetofinal-service-orders:latest                                                                                                                         0.0s
 => => unpacking to docker.io/library/projetofinal-service-orders:latest                                                                                                                      0.5s
 => [service-orders] resolving provenance for metadata file                                                                                                                                   0.0s
 => [service-users] resolving provenance for metadata file                                                                                                                                    0.0s
[+] build 3/3
 ✔ Image projetofinal-service-users  Built                                                                                                                                                    25.1s
 ✔ Image projetofinal-service-orders Built                                                                                                                                                    25.1s
 ✔ Image projetofinal-web            Built                                                                                                                                                    25.1s
===== [DEV] Build done ✅  (next: make run-dev) =====
===== Finished: 2026-12-03 11:09:23 · total time 0 min 34 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make run-dev
===== Started: 2026-12-03 11:09:44 · make run-dev =====
===== [DEV] Starting Docker Compose =====
docker compose up -d --wait
[+] up 54/54
 ✔ Image jaegertracing/all-in-one:1.60      Pulled                                                                                                                                             5.8s
 ✔ Image grafana/grafana:11.3.0             Pulled                                                                                                                                            15.3s
 ✔ Image prom/prometheus:v2.55.1            Pulled                                                                                                                                             9.2s
 ✔ Image postgres:16-alpine                 Pulled                                                                                                                                            14.9s
 ✔ Network projetofinal_app-network         Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_prometheus-data      Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_grafana-data         Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_postgres-orders-data Created                                                                                                                                            0.0s
 ✔ Container projetofinal-postgres-orders-1 Healthy                                                                                                                                           27.6s
 ✔ Container projetofinal-jaeger-1          Healthy                                                                                                                                           27.6s
 ✔ Container projetofinal-service-users-1   Healthy                                                                                                                                           27.4s
 ✔ Container projetofinal-service-orders-1  Healthy                                                                                                                                           27.4s
 ✔ Container projetofinal-prometheus-1      Healthy                                                                                                                                           27.4s
 ✔ Container projetofinal-web-1             Healthy                                                                                                                                           37.4s
 ✔ Container projetofinal-grafana-1         Healthy                                                                                                                                           27.4s

===== [DEV] Addresses and credentials =====
  BACKOFFICE (application)    http://localhost:8000       admin / admin
  Users API (Swagger)         http://localhost:8002/docs  token: make token-dev
  Orders API (Swagger)        http://localhost:8001/docs  token: make token-dev
  Grafana                     http://localhost:3000       admin / admin
  Prometheus                  http://localhost:9090       no login
  Jaeger (DEV only)           http://localhost:16686      no login
  SonarQube (make security)   http://localhost:9500       admin / ProjetoFinal.2026

  Create/edit/delete customers and orders: on the site, or make demo-dev (README, section 6)

===== Finished: 2026-12-03 11:10:37 · total time 0 min 53 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make test-dev
===== Started: 2026-12-03 11:10:46 · make test-dev =====
===== [DEV] Unit tests: service-users =====
cd service-users && ../.venv/bin/python -m pytest tests/ -v
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/service-users/../.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 27 items                                                                                                                                                                                

tests/test_users.py::test_health_does_not_require_auth PASSED                                                                                                                               [  3%]
tests/test_users.py::test_metrics_endpoint_does_not_require_auth PASSED                                                                                                                     [  7%]
tests/test_users.py::test_get_existing_user PASSED                                                                                                                                          [ 11%]
tests/test_users.py::test_get_nonexistent_user_returns_404 PASSED                                                                                                                           [ 14%]
tests/test_users.py::test_list_users_returns_all PASSED                                                                                                                                     [ 18%]
tests/test_users.py::test_list_users_without_token_returns_401 PASSED                                                                                                                       [ 22%]
tests/test_users.py::test_get_user_with_wrong_scope_returns_403 PASSED                                                                                                                      [ 25%]
tests/test_users.py::test_get_user_with_expired_token_returns_401 PASSED                                                                                                                    [ 29%]
tests/test_users.py::test_get_user_with_malformed_token_returns_401 PASSED                                                                                                                  [ 33%]
tests/test_users.py::test_token_signed_with_another_secret_returns_401 PASSED                                                                                                               [ 37%]
tests/test_users.py::test_token_from_another_issuer_returns_401 PASSED                                                                                                                      [ 40%]
tests/test_users.py::test_login_returns_token_with_all_scopes PASSED                                                                                                                        [ 44%]
tests/test_users.py::test_login_with_wrong_password_returns_401 PASSED                                                                                                                      [ 48%]
tests/test_users.py::test_login_with_unknown_user_returns_401 PASSED                                                                                                                        [ 51%]
tests/test_users.py::test_login_without_fields_returns_422 PASSED                                                                                                                           [ 55%]
tests/test_users.py::test_create_user PASSED                                                                                                                                                [ 59%]
tests/test_users.py::test_create_user_with_duplicate_email_returns_409 PASSED                                                                                                               [ 62%]
tests/test_users.py::test_create_user_with_invalid_email_returns_422 PASSED                                                                                                                 [ 66%]
tests/test_users.py::test_create_user_with_read_only_scope_returns_403 PASSED                                                                                                               [ 70%]
tests/test_users.py::test_create_user_without_token_returns_401 PASSED                                                                                                                      [ 74%]
tests/test_users.py::test_delete_user PASSED                                                                                                                                                [ 77%]
tests/test_users.py::test_delete_nonexistent_user_returns_404 PASSED                                                                                                                        [ 81%]
tests/test_users.py::test_delete_user_with_read_only_scope_returns_403 PASSED                                                                                                               [ 85%]
tests/test_users.py::test_update_user PASSED                                                                                                                                                [ 88%]
tests/test_users.py::test_update_nonexistent_user_returns_404 PASSED                                                                                                                        [ 92%]
tests/test_users.py::test_update_user_with_email_of_another_user_returns_409 PASSED                                                                                                         [ 96%]
tests/test_users.py::test_update_user_with_read_only_scope_returns_403 PASSED                                                                                                               [100%]

======================================================================================== warnings summary =========================================================================================
../.venv/lib/python3.12/site-packages/fastapi/testclient.py:1
  /home/daniel-almeida/Transferências/ProjetoFinal/.venv/lib/python3.12/site-packages/fastapi/testclient.py:1: StarletteDeprecationWarning: Using `httpx` with `starlette.testclient` is deprecated; install `httpx2` instead.
    from starlette.testclient import TestClient as TestClient  # noqa

-- Docs: https://docs.pytest.org/en/stable/how-to/capture-warnings.html
================================================================================== 27 passed, 1 warning in 0.45s ==================================================================================
===== [DEV] Unit tests: service-orders =====
cd service-orders && ../.venv/bin/python -m pytest tests/ -v
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/service-orders/../.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 19 items                                                                                                                                                                                

tests/test_orders.py::test_health_does_not_require_auth PASSED                                                                                                                              [  5%]
tests/test_orders.py::test_metrics_endpoint_does_not_require_auth PASSED                                                                                                                    [ 10%]
tests/test_orders.py::test_create_order_success PASSED                                                                                                                                      [ 15%]
tests/test_orders.py::test_create_order_user_not_found PASSED                                                                                                                               [ 21%]
tests/test_orders.py::test_create_order_without_token_returns_401 PASSED                                                                                                                    [ 26%]
tests/test_orders.py::test_create_order_with_read_only_scope_returns_403 PASSED                                                                                                             [ 31%]
tests/test_orders.py::test_get_nonexistent_order_returns_404 PASSED                                                                                                                         [ 36%]
tests/test_orders.py::test_list_orders_without_token_returns_401 PASSED                                                                                                                     [ 42%]
tests/test_orders.py::test_create_order_rejects_zero_or_negative_quantity PASSED                                                                                                            [ 47%]
tests/test_orders.py::test_created_order_is_persisted_and_listed PASSED                                                                                                                     [ 52%]
tests/test_orders.py::test_create_order_calls_users_with_service_token PASSED                                                                                                               [ 57%]
tests/test_orders.py::test_token_signed_with_another_secret_returns_401 PASSED                                                                                                              [ 63%]
tests/test_orders.py::test_delete_order PASSED                                                                                                                                              [ 68%]
tests/test_orders.py::test_delete_nonexistent_order_returns_404 PASSED                                                                                                                      [ 73%]
tests/test_orders.py::test_delete_order_with_read_only_scope_returns_403 PASSED                                                                                                             [ 78%]
tests/test_orders.py::test_update_order PASSED                                                                                                                                              [ 84%]
tests/test_orders.py::test_update_nonexistent_order_returns_404 PASSED                                                                                                                      [ 89%]
tests/test_orders.py::test_update_order_rejects_invalid_quantity PASSED                                                                                                                     [ 94%]
tests/test_orders.py::test_update_order_with_read_only_scope_returns_403 PASSED                                                                                                             [100%]

======================================================================================== warnings summary =========================================================================================
../.venv/lib/python3.12/site-packages/fastapi/testclient.py:1
  /home/daniel-almeida/Transferências/ProjetoFinal/.venv/lib/python3.12/site-packages/fastapi/testclient.py:1: StarletteDeprecationWarning: Using `httpx` with `starlette.testclient` is deprecated; install `httpx2` instead.
    from starlette.testclient import TestClient as TestClient  # noqa

-- Docs: https://docs.pytest.org/en/stable/how-to/capture-warnings.html
================================================================================== 19 passed, 1 warning in 0.33s ==================================================================================
===== [DEV] Unit tests passed ✅  (security tests, separate: make security) =====
===== Finished: 2026-12-03 11:10:47 · total time 0 min 1 s =====