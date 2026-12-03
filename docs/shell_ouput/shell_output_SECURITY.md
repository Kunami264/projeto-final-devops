daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ make security
===== Started: 2026-12-03 11:24:50 · make security =====
===== [SECURITY] pip-audit: Python dependencies (reports: tests/security/reports/pip-audit_*.txt) =====
TRIVY_IMAGE=aquasec/trivy:0.76.1 TRIVY_IMAGES= .venv/bin/python -m pytest tests/security -v -k pip_audit
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 6 items / 2 deselected / 4 selected                                                                                                                                                     

tests/security/test_vulnerabilidades.py::test_pip_audit_dependencias[service-orders/requirements-prd.txt] PASSED                                                                            [ 25%]
tests/security/test_vulnerabilidades.py::test_pip_audit_dependencias[service-orders/requirements-tracing.txt] PASSED                                                                        [ 50%]
tests/security/test_vulnerabilidades.py::test_pip_audit_dependencias[service-users/requirements-prd.txt] PASSED                                                                             [ 75%]
tests/security/test_vulnerabilidades.py::test_pip_audit_dependencias[service-users/requirements-tracing.txt] PASSED                                                                         [100%]

================================================================================ 4 passed, 2 deselected in 11.57s =================================================================================
===== [SECURITY] Trivy: Python dependencies (report: tests/security/reports/trivy_dependencies.txt) =====
TRIVY_IMAGE=aquasec/trivy:0.76.1 TRIVY_IMAGES= .venv/bin/python -m pytest tests/security -v -k trivy_dependencias
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 6 items / 5 deselected / 1 selected                                                                                                                                                     

tests/security/test_vulnerabilidades.py::test_trivy_dependencias PASSED                                                                                                                     [100%]

================================================================================ 1 passed, 5 deselected in 12.72s =================================================================================
===== [SONARQUBE] Starting the server (http://localhost:9500) =====
[+] up 6/6
 ✔ Image sonarqube:26.9.0.129388-community  Pulled                                                                                                                                           104.8s
 ✔ Network projetofinal_sonar-network       Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_sonarqube-data       Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_sonarqube-extensions Created                                                                                                                                            0.0s
 ✔ Volume projetofinal_sonarqube-logs       Created                                                                                                                                            0.0s
 ✔ Container projetofinal-sonarqube-1       Started                                                                                                                                            0.2s
===== [SECURITY] SonarQube: Python code analysis (report: tests/security/reports/sonarqube.txt) =====
INFO: Starting Pysonar 1.9.0.5762, the Sonar scanner CLI for Python
INFO: Enhance your workflow: Pair pysonar with SonarQube Server per your license or SonarQube Cloud for deeper analysis, and try SonarQube-IDE in your favourite IDE.
INFO: Starting the analysis...
INFO: Starting SonarScanner Engine...
INFO: Java 21.0.11 Eclipse Adoptium (64-bit)
INFO: Load global settings
INFO: Load global settings (done) | time=54ms
INFO: Server id: 147B411E-AaI7qIBa529OBesaGqJ2
INFO: Loading required plugins
INFO: Load plugins index
INFO: Load plugins index (done) | time=16ms
INFO: Load/download plugins
INFO: Load/download plugins (done) | time=16ms
INFO: Process project properties
INFO: Process project properties (done) | time=7ms
INFO: Project key: projeto-final
INFO: Base dir: /home/daniel-almeida/Transferências/ProjetoFinal
INFO: Working dir: /home/daniel-almeida/Transferências/ProjetoFinal/.scannerwork
INFO: Load project settings for component key: 'projeto-final'
INFO: Load quality profiles
INFO: Load quality profiles (done) | time=56ms
INFO: Load active rules
INFO: Load active rules (done) | time=159ms
INFO: Load analysis cache
INFO: Load analysis cache (404) | time=4ms
INFO: Preprocessing files...
INFO: 1 language detected in 28 preprocessed files (done) | time=33ms
INFO: 9 files ignored because of scm ignore settings
INFO: Loading plugins for detected languages
INFO: Load/download plugins
INFO: Load/download plugins (done) | time=5ms
INFO: Load project repositories
INFO: Load project repositories (done) | time=4ms
INFO: Indexing files...
INFO: Project configuration:
INFO: 28 files indexed (done) | time=5ms
INFO: Quality profile for py: Sonar way
INFO: ------------- Run sensors on module Projeto Final
INFO: Load metrics repository
INFO: Load metrics repository (done) | time=15ms
INFO: Sensor IaC YAML File Type Classification Sensor [iac]
INFO: Sensor IaC YAML File Type Classification Sensor [iac] (done) | time=1ms
INFO: Sensor IaC hadolint report Sensor [iac]
INFO: Sensor IaC hadolint report Sensor [iac] (done) | time=0ms
INFO: Sensor Java Config Sensor [iac]
INFO: There are no files to be analyzed for the Java language
INFO: Sensor Java Config Sensor [iac] (done) | time=0ms
INFO: Sensor IaC Docker Sensor [iac]
INFO: There are no files to be analyzed for the Docker language
INFO: Sensor IaC Docker Sensor [iac] (done) | time=0ms
INFO: Sensor Python Sensor [python]
INFO: Starting global symbols computation
INFO: 22 source files to be analyzed
INFO: 22/22 source files have been analyzed
INFO: Finished step global symbols computation in 520ms
INFO: Starting rules execution
INFO: 22 source files to be analyzed
INFO: 22/22 source files have been analyzed
INFO: Finished step rules execution in 596ms
INFO: The Python analyzer was able to leverage cached data from previous analyses for 0 out of 22 files. These files were not parsed.
INFO: Sensor Python Sensor [python] (done) | time=1365ms
INFO: Sensor Cobertura Sensor for Python coverage [python]
INFO: Sensor Cobertura Sensor for Python coverage [python] (done) | time=41ms
INFO: Sensor PythonXUnitSensor [python]
INFO: Sensor PythonXUnitSensor [python] (done) | time=22ms
INFO: Sensor Python Dependency Sensor [python]
INFO: Sensor Python Dependency Sensor [python] (done) | time=2ms
INFO: Sensor TextAndSecretsSensor [text]
INFO: Available processors: 10
INFO: Using 10 threads for analysis.
INFO: Start fetching files for the text and secrets analysis
INFO: Using Git CLI to retrieve dirty files
INFO: Retrieving language associated files and files included via "sonar.text.inclusions" that are tracked by git
INFO: Starting the text and secrets analysis
INFO: 22 source files to be analyzed for the text and secrets analysis
INFO: 22/22 source files have been analyzed for the text and secrets analysis
INFO: 5 files are ignored because they are untracked by git or has been modified
INFO: Sensor TextAndSecretsSensor [text] (done) | time=198ms
INFO: ------------- Run sensors on project
INFO: Sensor IaC Project Sensor [iac]
INFO: Sensor IaC Project Sensor [iac] (done) | time=0ms
INFO: Sensor Zero Coverage Sensor
INFO: Sensor Zero Coverage Sensor (done) | time=4ms
INFO: ------------- Gather SCA dependencies on project
INFO: Dependency analysis skipped
INFO: SCM Publisher SCM provider for this project is: git
INFO: SCM Publisher 20 source files to be analyzed
INFO: SCM Publisher 15/20 source files have been analyzed (done) | time=190ms
WARNING: Missing blame information for the following files:
WARNING:   * tests/integration/test_integration.py
WARNING:   * tests/security/test_vulnerabilidades.py
WARNING:   * scripts/demo.py
WARNING:   * scripts/get_token.py
WARNING:   * tests/conftest.py
WARNING: This may lead to missing/broken features in SonarQube
INFO: CPD Executor 2 files had no CPD blocks
INFO: CPD Executor Calculating CPD for 12 files
INFO: CPD Executor CPD calculation finished (done) | time=8ms
INFO: SCM revision ID '4665be212e110510474a7d246f9683ef237cb34d'
INFO: Analysis report generated in 79ms, dir size=462.0 kB
INFO: Analysis report compressed in 25ms, zip size=141.6 kB
INFO: Analysis report uploaded in 205ms
INFO: ------------- Check Quality Gate status
INFO: Waiting for the analysis report to be processed (max 300s)
INFO: QUALITY GATE STATUS: PASSED - View details on http://localhost:9500/dashboard?id=projeto-final
INFO: Analysis total time: 8.175 s
INFO: SonarScanner Engine completed successfully
# SonarQube — projeto-final (2026-12-03 11:27)
Quality gate: OK
Open issues: 0
  (SonarQube stopped to free memory; dashboard: make sonar-up and http://localhost:9500)
===== [SECURITY] Trivy: images ghcr.io/kunami264/projeto-final-devops/service-orders:main ghcr.io/kunami264/projeto-final-devops/service-orders:stg ghcr.io/kunami264/projeto-final-devops/service-users:main ghcr.io/kunami264/projeto-final-devops/service-users:stg ghcr.io/kunami264/projeto-final-devops/web:main ghcr.io/kunami264/projeto-final-devops/web:stg (reports: tests/security/reports/trivy_image_*.txt) =====
======================================================================================= test session starts =======================================================================================
platform linux -- Python 3.12.13, pytest-9.1.1, pluggy-1.7.0 -- /home/daniel-almeida/Transferências/ProjetoFinal/.venv/bin/python
cachedir: .pytest_cache
rootdir: /home/daniel-almeida/Transferências/ProjetoFinal
configfile: pytest.ini
plugins: platformdirs-4.14.9, anyio-4.16.0
collected 11 items / 5 deselected / 6 selected                                                                                                                                                    

tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/service-orders:main] PASSED                                                               [ 16%]
tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/service-orders:stg] PASSED                                                                [ 33%]
tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/service-users:main] PASSED                                                                [ 50%]
tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/service-users:stg] PASSED                                                                 [ 66%]
tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/web:main] PASSED                                                                          [ 83%]
tests/security/test_vulnerabilidades.py::test_trivy_imagem[ghcr.io/kunami264/projeto-final-devops/web:stg] PASSED                                                                           [100%]

================================================================================= 6 passed, 5 deselected in 3.31s =================================================================================
===== [SECURITY] Summary =====
  ✓ security-pip-audit
  ✓ security-trivy
  ✓ sonar
  ✓ security-images
  Reports in tests/security/reports:
    pip-audit_service-orders_requirements-prd.txt
    pip-audit_service-orders_requirements-tracing.txt
    pip-audit_service-users_requirements-prd.txt
    pip-audit_service-users_requirements-tracing.txt
    sonarqube.txt
    trivy_dependencies.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_service-orders_main.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_service-orders_stg.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_service-users_main.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_service-users_stg.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_web_main.txt
    trivy_image_ghcr.io_kunami264_projeto-final-devops_web_stg.txt
===== Finished: 2026-12-03 11:27:41 · total time 2 min 51 s =====
daniel-almeida@daniel-ubuntu:~/Transferências/ProjetoFinal$ 