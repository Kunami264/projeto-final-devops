# Plataforma de Gestão de Clientes e Encomendas

Solução de gestão de clientes e encomendas baseada em microsserviços, com entrega contínua em três ambientes (DEV, STG e PRD), autenticação centralizada e monitorização integrada.

O presente documento descreve a solução e o procedimento de instalação, utilização e manutenção em cada ambiente.

- [1. Descrição da solução](#1-descrição-da-solução)
- [2. Arquitetura](#2-arquitetura)
- [3. Pré-requisitos e permissões](#3-pré-requisitos-e-permissões)
- [4. Instalação e execução](#4-instalação-e-execução)
- [5. Acessos e credenciais](#5-acessos-e-credenciais)
- [6. Utilização do site de gestão](#6-utilização-do-site-de-gestão)
- [7. Monitorização](#7-monitorização)
- [8. Paragem e limpeza](#8-paragem-e-limpeza)
- [9. Resolução de problemas](#9-resolução-de-problemas)
- [10. Referência técnica](#10-referência-técnica)
- [11. Considerações para utilização em produção real](#11-considerações-para-utilização-em-produção-real)

---

## 1. Descrição da solução

A plataforma destina-se a organizações que necessitam de registar os seus clientes e as respetivas encomendas. Disponibiliza:

- um **site de gestão** (backoffice), no qual os funcionários criam, consultam, editam e apagam clientes e encomendas;
- uma **API REST**, com respostas em JSON, que permite a integração com outras aplicações (loja online, aplicação móvel).

### Benefícios

| Benefício | Como é assegurado |
|---|---|
| Entregas rápidas e controladas | Cada alteração é analisada, testada e publicada automaticamente pela ordem DEV → STG → PRD. Pelo pipeline, a versão que chega a produção é exatamente a que foi validada em STG |
| Disponibilidade e escalabilidade | Em produção, cada serviço arranca com uma réplica (cabe numa VM pequena) e as duas API escalam automaticamente em função da carga, até 6 réplicas |
| Proteção dos dados | Em produção existe um único ponto de entrada, em HTTPS, e todas as operações exigem autenticação e a permissão adequada |
| Deteção precoce de problemas | Análise de vulnerabilidades do código, das dependências e das imagens antes de cada entrega; métricas e alertas em tempo real em DEV e STG; rastreio de pedidos entre serviços em DEV |
| Reprodutibilidade | Cada ambiente é criado com dois comandos e totalmente removido com um |

### Ambientes

| Ambiente | Plataforma | Finalidade |
|---|---|---|
| **DEV** | Docker Compose | Desenvolvimento, testes unitários e testes de vulnerabilidades do código |
| **STG** | Kubernetes (MicroK8s), *namespace* `staging` | Validação: testes de integração e *smoke*, com monitorização (Prometheus e Grafana). As imagens aprovadas podem ser promovidas para PRD sem novo *build* |
| **PRD** | Kubernetes (MicroK8s), *namespace* `production` | Exploração, em HTTPS. Sobe sozinho: só a aplicação e o Ingress, sem STG nem monitorização no cluster |

---

## 2. Arquitetura

![Arquitetura (HLD) — PRD](docs/20261110-HLDProjetoFinal-DevOps.drawio.png)

O HLD principal mostra o ambiente de **produção (PRD)** na perspetiva do cliente, em cinco passos numerados:

1. O cliente abre `https://10.211.55.4` (o IP da VM) no browser, ou `https://projeto-final.localhost` dentro da própria VM, e entra pela porta **443** (HTTPS), a única aberta. A porta 80 apenas redireciona para a 443. Nenhum dos endereços precisa de DNS nem de alterar o `/etc/hosts`.
2. O Ingress NGINX termina o HTTPS e entrega o pedido ao serviço certo: o site (`/`), a API de clientes (`/users`) ou a API de encomendas (`/orders`).
3. No login (`/auth/token`), a API de clientes confirma o utilizador e a password e devolve um token de acesso (JWT).
4. Cada API valida o token antes de responder. A API de encomendas confirma o cliente na API de clientes.
5. Os dados ficam no PostgreSQL, em volume persistente.

As APIs e a base de dados não têm porta aberta para fora, e as NetworkPolicies só permitem as ligações desenhadas. Cada ambiente tem o seu próprio HLD, todos no formato praticado nas aulas (M2-11): o servidor Ubuntu, a rede em tubo com a sub-rede, os contentores ou *pods* ligados à rede, as etiquetas de portas (VM : destino), a NAT e o painel *Network Info*. As portas de DEV estão a amarelo, as de STG a azul e as de PRD a vermelho, e os números 1 a 5 marcam nas peças os passos do percurso.

**DEV — Docker Compose** (acesso por `localhost`; rede `app-network` `172.30.10.0/24`, SonarQube na `sonar-network` `172.30.20.0/24`):

![HLD de DEV](docs/20261110-HLDProjetoFinal-DevOps-DEV.drawio.png)

**STG — Kubernetes (MicroK8s)** (acesso só dentro da VM, por *port-forward* em `127.0.0.1`):

![HLD de STG](docs/20261110-HLDProjetoFinal-DevOps-STG.drawio.png)

Tudo corre numa VM Ubuntu 24.04 (`10.211.55.4`). Os ficheiros `.drawio.png` são ao mesmo tempo a imagem e o diagrama editável (abrem-se diretamente no draw.io). O processo de implementação, as decisões de design e as ferramentas e bibliotecas utilizadas estão descritos no documento [`docs/passo-8.md`](docs/passo-8.md).

| Componente | Função |
|---|---|
| **web** | Site de gestão, servido por nginx |
| **service-users** | API de clientes (FastAPI); faz também o login e emite os *tokens* JWT |
| **service-orders** | API de encomendas (FastAPI); valida cada cliente junto do `service-users` |
| **PostgreSQL** | Base de dados, com armazenamento persistente |
| **Prometheus** | Recolha de métricas (DEV e STG) |
| **Grafana** | Painéis e alertas (DEV e STG) |
| **Jaeger** | Rastreio distribuído (OpenTelemetry), apenas em DEV |
| **SonarQube** | Análise de vulnerabilidades e qualidade do código Python (servidor local em Docker) |
| **pip-audit** e **Trivy** | Análise de vulnerabilidades das dependências Python e das imagens Docker |

No cluster, as ferramentas de monitorização residem no *namespace* `observability` e monitorizam apenas STG: PRD não tem observabilidade (nem métricas, nem rastreio).

---

## 3. Pré-requisitos e permissões

A solução foi validada em Ubuntu 22.04, 24.04 e 26.04 (secção 3.1). Antes do primeiro `make build-dev`, o comando seguinte verifica a máquina e indica, para cada falha, a secção que a resolve:

```bash
make check
```

### 3.1 Máquina

| Recurso | Mínimo | Observações |
|---|---|---|
| Memória | 8 GB (com PRD sozinho, a máquina de teste de 8 GB usou cerca de 1,6 GB) | Cada ambiente sobe sozinho e nenhum precisa de outro em cima. Os *builds* e os testes unitários e de segurança só precisam do Docker, sem nenhum ambiente a correr |
| CPU | 4 núcleos | Com 2 núcleos funciona, mais devagar |
| Disco livre | 30 GB | Imagens Docker, imagens do cluster e volumes |
| Arquitetura | x86_64 ou arm64 | As imagens usadas existem para as duas arquiteturas. Funciona em VM (por exemplo VirtualBox ou Parallels com Ubuntu 24.04) ou em PC físico; não é preciso *nested virtualization*. `make check` mostra a arquitetura e o tipo de virtualização |
| Relógio | Sincronizado (NTP) | Uma hora errada invalida os *tokens* do cluster e da aplicação: `sudo timedatectl set-ntp true` |
| Rede | Acesso à Internet | Descarregamento de imagens (Docker Hub, quay.io, registry.k8s.io, GHCR) e da base de dados de vulnerabilidades do Trivy |

O projeto é desenvolvido em ARM e STG e PRD foram testados nessa arquitetura em Ubuntu 22.04 (MicroK8s 1.30), 24.04 (1.33 e 1.35) e 26.04 (1.36, com o `sudo-rs`): construir, subir, testar, parar e voltar a ligar o cluster, reiniciar a máquina e limpar. O *workflow* `.github/workflows/e2e-x86.yml` confirma que também corre em x86_64: numa máquina Ubuntu 24.04 limpa, com um utilizador nos grupos `docker` e `microk8s` e **sem `sudo`**, exceto para `microk8s start` e `microk8s stop`, sobe e valida STG, para o cluster, sobe PRD, corre `make clean` e volta a subir PRD.

### 3.2 Programas

São pré-requisitos: o projeto usa-os, mas não os instala nem os atualiza (o `make check` confirma que existem). A instalação de cada um é a do respetivo fornecedor, que pode mudar com as versões; os comandos abaixo são os de Ubuntu, à data.

```bash
sudo apt update && sudo apt install -y make git curl openssl psmisc python3 python3-venv
```

| Programa | Utilização | Instalação |
|---|---|---|
| Docker Engine e Compose v2 | DEV, construção das imagens, SonarQube e Trivy | <https://docs.docker.com/engine/install/ubuntu/> (inclui o `docker-compose-plugin`) |
| MicroK8s | STG e PRD | <https://microk8s.io/docs/getting-started> (no Ubuntu: `sudo snap install microk8s --classic`; ver 3.4) |
| Helm | Instalação da aplicação no cluster | <https://helm.sh/docs/intro/install/> (no Ubuntu: `sudo snap install helm --classic`) |
| Python 3.12 ou superior, com `venv` (STG e PRD também funcionam com o 3.10 do Ubuntu 22.04) | Testes e *scripts* (ambiente virtual `.venv`) | `python3` e `python3-venv` (comando acima) |
| `make`, `git`, `curl`, `openssl`, `fuser` | Comandos do projeto, certificado TLS e *port-forwards* | Comando acima (`fuser` está no pacote `psmisc`) |

O Trivy não precisa de ser instalado: corre num contentor (`aquasec/trivy`). O pip-audit e o `pysonar` são instalados no `.venv`.

### 3.3 Permissões do utilizador

| Permissão | Para quê | Como obter |
|---|---|---|
| Acesso ao Docker | Todos os comandos `make` usam `docker` diretamente | `sudo usermod -aG docker $USER` e iniciar nova sessão (ou `newgrp docker`) |
| Acesso ao MicroK8s | Todos os comandos `make` de STG e PRD | `sudo usermod -aG microk8s $USER` e iniciar nova sessão (ou `newgrp microk8s`) |
| Administrador | Instalar os programas (3.2 e 3.4) e adicionar o utilizador aos dois grupos. Depois, só para ligar e parar o MicroK8s (3.5) | Utilizador com `sudo`, ou o administrador corre `sudo microk8s start` quando o MicroK8s estiver parado |
| Portas livres | Acesso aos serviços | DEV: 8000–8002, 3000, 9090, 16686, 4317 e 9500 (SonarQube). STG: 8100–8102. Ferramentas do cluster: 3100 e 9190. PRD: 80 e 443 |

`make check` confirma estas permissões antes do primeiro *build*.

### 3.4 MicroK8s (uma única vez)

O MicroK8s é um pré-requisito, como o Docker: o projeto usa-o, mas não o instala nem o atualiza. A instalação é a do fornecedor, que pode mudar com as versões: [documentação do MicroK8s](https://microk8s.io/docs/getting-started). No Ubuntu, à data, é:

```bash
sudo snap install microk8s --classic
```

```bash
sudo usermod -aG microk8s $USER
```

Iniciar nova sessão (ou `newgrp microk8s`) para o grupo ficar ativo.

Dentro do cluster, o DNS, o armazenamento e as métricas são aplicados por `make run-stg` e `make run-prd`, e o Ingress por `make run-prd`, a partir dos manifestos que vêm com o MicroK8s (e do Ingress do projeto). Não alteram a máquina, e `make clean` remove-os. Não é preciso ativar nenhum *addon*.

### 3.5 Uso de `sudo`: só para ligar e parar o MicroK8s

Os comandos do projeto correm com o utilizador normal, que só precisa dos grupos `docker` e `microk8s`, e não instalam nada na máquina:

- **Cluster:** o `microk8s enable`, `disable` e `ctr` pedem `sudo` por dentro, por isso não são usados. `scripts/microk8s.sh` aplica com `kubectl` os manifestos que vêm com o MicroK8s (DNS, armazenamento e métricas) e o Ingress do projeto (`k8s/ingress/`), e carrega as imagens pelo *socket* do containerd.
- **Endereço de PRD:** `projeto-final.localhost` aponta sempre para a própria máquina, e de fora usa-se o IP. Não é preciso alterar o `/etc/hosts`.
- **Ligar e parar o MicroK8s:** o Ubuntu só permite isto ao administrador. O MicroK8s arranca com a máquina, por isso normalmente já está ligado. Se estiver parado, os comandos `make` que usam o cluster (`run-stg`, `run-prd`, `clean`, etc.) ligam-no com o comando do próprio MicroK8s, depois de mostrar o comando e explicar porquê; o `sudo` pede a palavra-passe do utilizador:

  ```text
  ===== [K8S] 11:00:30 MicroK8s is stopped: starting it (usually 1-2 min) =====
    Ubuntu only lets administrators start and stop MicroK8s, so this step uses sudo.
    command: sudo microk8s start
    sudo will ask for the password of ubuntu:
  ```

  `make stop-cluster` faz o mesmo com `sudo microk8s stop`, mantendo os dados. Se o utilizador não puder usar `sudo` (ou não houver terminal), o `make` para e indica o comando, para o administrador o correr; depois, basta repetir o comando `make`.

Em sistemas sem MicroK8s (macOS ou Windows), a solução executa igualmente num cluster [kind](https://kind.sigs.k8s.io/), criado com `kind create cluster --name dev`. O `Makefile` deteta automaticamente o cluster disponível e os comandos são os mesmos. As diferenças estão no acesso a PRD (secção 4.3) e em ligar e parar o cluster, que no kind só precisa do Docker, sem `sudo`.

Obtenção do projeto:

```bash
git clone git@github.com:Kunami264/projeto-final-devops.git
```

```bash
cd projeto-final-devops
```

---

## 4. Instalação e execução

Todas as operações são realizadas através do `make`. As mensagens do `make` e dos *scripts* estão em inglês, sem acentos, para se lerem bem em qualquer terminal. Os comandos demorados mostram, logo no início, a data e a hora de arranque e, na última linha, a hora de fim e a duração total; durante as esperas, mostram a hora, o tempo decorrido e o limite. Cada ambiente segue a mesma sequência e sobe sozinho, sem precisar de outro ambiente em cima:

```text
DEV:  make build-dev → make run-dev → make test-dev
STG:  make build-stg → make run-stg → make test-stg
PRD:  make run-prd   (requer STG validado: build-stg → run-stg → test-stg; alternativas: make build-prd ou make pull-prd)
```

Os *builds* (`build-*`) e os testes de segurança (`make security`: pip-audit, Trivy e SonarQube) só usam o Docker: não precisam do cluster nem de nenhum ambiente a correr. Os testes de segurança estão separados dos unitários (`make test-dev`) e dos de integração (`make test-stg`), e cada ferramenta grava o seu relatório (secção 10.2). Para levar para PRD exatamente as imagens validadas em STG, `make test-stg` promove-as (`stg` → `main`, sem novo *build*) e substitui o `make build-prd`; antes de `make run-prd`, `make stop-stg stop-infra` liberta a memória de STG.

A lista completa de comandos é apresentada por `make help`.

### 4.1 DEV

| Passo | Comando | Resultado |
|---|---|---|
| 1. Construção | `make build-dev` | Cria o ambiente virtual Python (`.venv`) e constrói as imagens Docker |
| 2. Arranque | `make run-dev` | Inicia todos os serviços e apresenta os endereços e as credenciais |
| 3. Testes unitários | `make test-dev` | Executa os testes unitários dos dois serviços. Não precisam do ambiente a correr |
| 4. Testes de segurança | `make security` | pip-audit, Trivy e SonarQube, com um relatório por ferramenta em `tests/security/reports/` (secção 10.2). Só precisam do Docker; para poupar memória, pode parar-se antes o ambiente com `make stop-dev` |
| 5. Demonstração (opcional) | `make demo-dev` | Autentica-se e cria, edita e apaga um cliente e uma encomenda |
| 6. Paragem | `make stop-dev` | Para os serviços, incluindo o SonarQube, mantendo os dados |

Após o arranque, o site de gestão fica disponível em <http://localhost:8000>.

### 4.2 STG

STG é o ambiente de validação. As imagens aprovadas aqui podem seguir para PRD sem novo *build*.

| Passo | Comando | Resultado |
|---|---|---|
| 1. Construção | `make build-stg` | Constrói as três imagens em paralelo, com as dependências de produção (só Docker, sem cluster), e instala no `.venv` os módulos de teste. Se DEV estiver a correr, sugere `make stop-dev`, para os dois ambientes não disputarem a memória |
| 2. Arranque | `make run-stg` | Liga o MicroK8s se estiver parado, prepara o cluster (DNS, armazenamento e métricas), instala a monitorização de STG, carrega as imagens no cluster (só as que mudaram) e instala a aplicação |
| 3. Validação | `make test-stg` | Executa os testes de integração e *smoke* contra o cluster. Se forem aprovados, promove as imagens para PRD (`stg` → `main`, sem novo *build*). `make integration-stg` executa apenas os testes |
| 4. Paragem | `make stop-stg stop-infra` | Remove a aplicação e a monitorização de STG, para libertar memória antes de PRD |
| 5. Demonstração (opcional) | `make demo-stg` | Cria, edita e apaga um cliente e uma encomenda |

STG não é exposto para o exterior do cluster. O acesso faz-se por *port-forward*, mantendo em execução num terminal:

```bash
make forward-stg
```

O site de gestão fica então disponível em <http://localhost:8100>.

### 4.3 PRD

PRD sobe sozinho: no cluster ficam apenas a aplicação (`production`), o Ingress controller (`ingress`) e os componentes do MicroK8s (`kube-system`). Os *namespaces* `staging` e `observability` não são necessários; se existirem, `make run-prd` avisa e indica `make stop-stg stop-infra`. PRD não tem observabilidade: o rastreio distribuído (OpenTelemetry) existe apenas em DEV, e as métricas (Prometheus e Grafana) apenas em DEV e STG.

| Passo | Comando | Resultado |
|---|---|---|
| 1. Imagens | `make build-stg run-stg test-stg` | Caminho recomendado: PRD recebe as imagens validadas em STG. Depois, `make stop-stg stop-infra` liberta a memória: STG não precisa de ficar a correr. Alternativas: `make build-prd` (constrói só as imagens de PRD) ou `make pull-prd` (descarrega-as do GHCR) |
| 2. Publicação (opcional) | `make push-prd` | Publica as imagens no registo (GHCR), para outra máquina as descarregar |
| 3. Arranque | `make run-prd` | Começa por verificar as imagens: se faltarem, para logo e indica os comandos a executar, por ordem. Depois liga o MicroK8s se estiver parado, prepara o cluster (incluindo o Ingress), gera o certificado TLS, carrega as imagens e sobe a aplicação em HTTPS. As imagens promovidas de STG já estão no cluster: recebem só a etiqueta `main`, sem nova cópia |
| 4. Verificação | `make status-prd` | Apresenta as réplicas, os *health-checks*, o escalonamento automático e o Ingress |

Na máquina do cluster, o site responde em `projeto-final.localhost`; de outro computador da rede, no IP da máquina (o `make run-prd` mostra-o).

O site de gestão fica disponível em <https://projeto-final.localhost/>. Os pedidos em HTTP são redirecionados para HTTPS. O certificado gerado é autoassinado, pelo que o navegador apresenta um aviso na primeira visita.

Em cluster kind, o ponto de entrada não ocupa a porta 443 da máquina: é necessário manter em execução `make forward-prd` e utilizar <https://projeto-final.localhost:8443/>.

A disponibilidade em produção é assegurada pelos *health-checks* do Kubernetes (*readiness* e *liveness*) e pelo escalonamento automático.

**Tempo de arranque.** O que mais demora é a primeira vez: o cluster descarrega as imagens dos seus componentes (rede, DNS, armazenamento, métricas e Ingress), o que depende da rede, e cada imagem do projeto é copiada do Docker para o cluster, o que depende do disco. Nas vezes seguintes:

- uma imagem que já está no cluster, sem alterações, não volta a ser copiada (`already in the cluster, unchanged`);
- as imagens promovidas de STG para PRD são as mesmas: recebem só a etiqueta `main` no cluster, sem cópia (`same image as …: tagged in the cluster, no copy`);
- o `metrics-server`, que só serve o HPA, arranca em segundo plano: o `make` não espera por ele. Até estar pronto, `make status-prd` mostra o HPA com `cpu: <unknown>` e 1 réplica, o que é normal.

**Réplicas em PRD.** Sem carga, corre **1 pod de cada**: `web`, `service-users`, `service-orders` e `postgres-orders`, como no HLD (`×1`). As duas APIs têm escalonamento automático (HPA) até 6 réplicas (`×1–6` no HLD; o limite inicial era 3, mas nos testes de carga não chegava): só sobem quando o CPU médio passa 70 % do pedido durante 2 minutos, e começam a reduzir cinco minutos depois de a carga acabar, até voltarem a 1. O site e a base de dados têm sempre 1 réplica.

```text
production   postgres-orders-…   1/1   Running
production   service-orders-…    1/1   Running
production   service-users-…     1/1   Running
production   web-…               1/1   Running
```

Numa versão anterior podia aparecer uma 2.ª réplica do `service-orders` sem carga. No arranque, o serviço chega a usar mais de 80 % do CPU pedido, e o HPA escalava de imediato. Agora o HPA só escala se a carga durar 2 minutos, pelo que ignora o arranque. Passou também a usar só o CPU, porque a memória de um serviço Python não desce ao acrescentar réplicas. `make status-prd` mostra as réplicas e o estado do HPA.

---

## 5. Acessos e credenciais

Sempre que é solicitada autenticação: utilizador **`admin`**, palavra-passe **`admin`**.

| | DEV | STG | PRD |
|---|---|---|---|
| **Condição prévia** | `make run-dev` | `make forward-stg` (site) e `make forward-infra` (ferramentas) | — |
| **Site de gestão** | <http://localhost:8000> | <http://localhost:8100> | <https://projeto-final.localhost/> ou `https://<IP da máquina>/` |
| **Grafana** | <http://localhost:3000> | <http://localhost:3100> | — (sem observabilidade em PRD) |
| **Prometheus** | <http://localhost:9090> | <http://localhost:9190> | — (sem observabilidade em PRD) |
| **Jaeger** | <http://localhost:16686> | — (rastreio só em DEV) | — |
| **SonarQube** | <http://localhost:9500> (`make sonar-up`) | — | — |

- O site de gestão, as APIs, o Grafana e o SonarQube exigem autenticação. O SonarQube é iniciado por `make security` e parado no fim da análise, para libertar memória; para consultar o painel: `make sonar-up`. Usa o utilizador **`admin`** com a palavra-passe **`ProjetoFinal.2026`**, definida na primeira execução. O Prometheus e o Jaeger não dispõem de ecrã de autenticação.
- No cluster, as ferramentas de monitorização (só STG) não são expostas para o exterior; o acesso faz-se exclusivamente através de `make forward-infra`.
- As credenciais indicadas são de demonstração e devem ser alteradas antes de qualquer utilização com dados reais (secção 11).

---

## 6. Utilização do site de gestão

O funcionamento é idêntico nos três ambientes; apenas o endereço difere (secção 5).

### 6.1 Autenticação

Introduzir o utilizador e a palavra-passe e selecionar **Entrar**. A sessão mantém-se enquanto a página estiver aberta; fechar ou recarregar a página termina a sessão.

### 6.2 Clientes

No separador **Clientes**:

| Operação | Procedimento |
|---|---|
| Criar | Selecionar **Novo cliente**, preencher *Nome* e *Email* e **Guardar** |
| Editar | Selecionar **Editar** na linha do cliente, alterar os dados e **Guardar** |
| Apagar | Selecionar **Apagar** na linha do cliente e confirmar |

Não são admitidos dois clientes com o mesmo endereço de email.

### 6.3 Encomendas

No separador **Encomendas**:

| Operação | Procedimento |
|---|---|
| Criar | Selecionar **Nova encomenda**, escolher o *Cliente*, preencher *Artigo* e *Quantidade* e **Guardar** |
| Editar | Selecionar **Editar** na linha da encomenda, alterar o artigo ou a quantidade e **Guardar** |
| Apagar | Selecionar **Apagar** na linha da encomenda e confirmar |

A criação de uma encomenda exige a existência de pelo menos um cliente. O cliente associado a uma encomenda não é alterável após a criação.

### 6.4 Persistência dos dados

Os clientes e as encomendas são guardados numa base de dados PostgreSQL com armazenamento persistente, pelo que se mantêm após o reinício dos serviços ou a atualização da aplicação.

- Cada ambiente dispõe da sua própria base de dados. Os dados criados em DEV não existem em STG nem em PRD, o que garante que os testes nunca afetam os dados de produção.
- Os comandos `make stop-dev`, `make stop-stg`, `make stop-prd` e `make stop-cluster` preservam os dados.
- Apenas os comandos `make clean...` eliminam os dados; no arranque seguinte são repostos três clientes de exemplo.

### 6.5 Conta de acesso

Os clientes registados no site são os clientes da organização. O acesso ao site e às APIs faz-se com uma única conta, definida por configuração (por omissão **`admin`** / **`admin`**):

| Ambiente | Onde se altera |
|---|---|
| DEV | `docker-compose.yml`: `AUTH_ADMIN_USERNAME` e `AUTH_ADMIN_PASSWORD` do `service-users` |
| STG / PRD | `helm/values-staging.yaml` / `helm/values-production.yaml`: `auth.adminUsername` e `auth.adminPassword` (no pipeline, *Secrets* do GitHub) |

O login devolve um *token* JWT válido durante 30 minutos (`auth.tokenTtlSeconds`), assinado com `auth.jwtSecret`; quando expira, o site pede novo login.

---

## 7. Monitorização

A monitorização existe em DEV e STG; PRD não tem observabilidade. Para que existam dados, deve utilizar-se previamente o site ou executar `make demo-dev` (ou `make demo-stg`) algumas vezes.

| Ferramenta | Procedimento | Informação disponível |
|---|---|---|
| **Grafana** | *Dashboards* → *service-users / service-orders — visão geral* | Pedidos por segundo, taxa de erros, tempos de resposta (mediana e percentil 95) e pedidos por operação. Em *Alerting* → *Alert rules* encontram-se três alertas: taxa de erros elevada, respostas lentas e serviço indisponível |
| **Prometheus** | *Status* → *Targets* | Estado da recolha de métricas; os dois serviços devem apresentar o estado `UP` |
| **Jaeger** (DEV) | Selecionar o serviço `service-orders` e *Find Traces* | Percurso de cada pedido entre os dois serviços, com a duração de cada etapa e a identificação de erros |

Exemplo de consulta no Prometheus:

```text
sum(rate(http_requests_total[5m])) by (service)
```

---

## 8. Paragem e limpeza

| Comando | Efeito |
|---|---|
| `make stop-dev`, `make stop-stg`, `make stop-prd` | Para o ambiente, preservando os dados e as imagens |
| `make clean-dev` | Limpeza Docker completa: `docker compose down -v --rmi all --remove-orphans`, paragem de todos os contentores, `docker system prune -af --volumes`, `volume prune`, `network prune` e `builder prune`; remove ainda o `.venv` e os ficheiros temporários e apresenta `docker system df`. **Elimina os dados** |
| `make clean-stg` | Remove a aplicação e o *namespace* `staging`, todas as imagens do projeto (no cluster e no Docker). **Elimina os dados** |
| `make clean-prd` | Remove a aplicação, o *namespace* `production` (com o Secret TLS) e o certificado gerado em `.certs`. **Elimina os dados** |
| `make stop-infra` | Remove a monitorização de STG (Prometheus e Grafana), para libertar memória |
| `make stop-cluster` | Para o MicroK8s e liberta toda a memória, mantendo os dados. `make run-stg` / `make run-prd` voltam a ligá-lo. Ambos usam `sudo` (secção 3.5) |
| `make clean-infra` | Remove a monitorização de STG, o Ingress controller, o RBAC de cluster do Prometheus, as imagens de terceiros carregadas no cluster e os componentes que o projeto instalou no cluster (métricas, armazenamento e DNS) |
| `make sonar-down` | Para o SonarQube, preservando as análises |
| `make clean-sonar` | Remove o SonarQube: contentor, volumes (análises) e imagem |
| `make clean` | Executa todas as limpezas anteriores, apaga os recursos que restem em todos os *namespaces* (`kubectl delete all --all --all-namespaces`, incluindo o `kube-system`) e as imagens do cluster sem uso (`ctr images prune --all`), e remove os ficheiros de acesso ao cluster (`kubeconfig-*.yaml`) e os *port-forwards* ativos |

Após `make clean` não subsiste qualquer recurso do projeto no cluster nem na máquina; permanece apenas o MicroK8s instalado. O `delete all` apaga também a rede do cluster (Calico), que vem com o MicroK8s e que este não volta a criar sozinho. O `make run-stg` ou `make run-prd` seguinte deteta que falta e repõe-na a partir do próprio MicroK8s (`microk8s kubectl apply -f /var/snap/microk8s/current/args/cni-network/cni.yaml`), e volta a instalar o DNS, o armazenamento, as métricas e o Ingress. Depois da limpeza, o único recurso que se vê no cluster é o serviço `kubernetes`, que o próprio Kubernetes recria sempre. Se o MicroK8s estiver parado, `make clean` liga-o primeiro; se não o puder ligar, falha logo, sem apagar nada. Em cluster kind (testes locais), o `delete all` salta os *namespaces* do próprio cluster, porque a rede do kind não se repõe sozinha. **Atenção:** `make clean-dev` (incluído em `make clean`) para e remove todos os contentores, imagens e volumes Docker da máquina, e não apenas os deste projeto. Em cluster kind, o nó do cluster é preservado.

**Entrega:** `make zip` gera `ProjetoFinal.zip` a partir do Git (`git archive`), com a pasta `ProjetoFinal/` na raiz e sem ficheiros locais (`.venv`, certificados, relatórios, pastas do computador). Exige que as alterações estejam em *commit*.

---

## 9. Resolução de problemas

| Mensagem | Causa | Resolução |
|---|---|---|
| `MicroK8s is stopped: starting it` e um pedido de palavra-passe | O MicroK8s está parado e só o administrador o pode ligar (secção 3.5) | Introduzir a palavra-passe do utilizador: o `make` corre `sudo microk8s start` e continua |
| `Could not run: sudo microk8s start` | O utilizador não pode usar `sudo`, a palavra-passe falhou, ou não há terminal (pipeline) | Correr `sudo microk8s start` num terminal (ou pedir ao administrador) e repetir o comando `make` |
| `MicroK8s is not installed` | Falta o pré-requisito MicroK8s | Instalá-lo (secção 3.4, com a documentação do fornecedor) |
| `Ports 80/443 are already used by another Ingress controller` | O cluster tem outro Ingress (por exemplo o Traefik do addon `ingress` do MicroK8s 1.36) | PRD traz o seu próprio Ingress e precisa das portas. O administrador desativa o outro (`microk8s disable ingress`, que pede a palavra-passe) |
| `PRD cannot start yet` ao executar `make run-prd` | Faltam as imagens de PRD | Executar os comandos indicados, por ordem: `make build-stg`, `make run-stg`, `make test-stg` (ou `make build-prd` / `make pull-prd`) |
| `kubernetes cluster unreachable` ao utilizar o `helm` diretamente | O Helm não tem indicação do cluster a utilizar | Executar `make kubeconfig` e acrescentar `--kubeconfig kubeconfig-make.yaml` ao comando. Os comandos `make` fazem-no automaticamente |
| `UPGRADE FAILED: "projeto-final" has no deployed releases` | Uma instalação anterior foi interrompida | Os comandos `make run-stg` e `make run-prd` e o pipeline removem automaticamente a instalação incompleta |
| `SonarQube rejected the credentials` | A palavra-passe do SonarQube foi alterada manualmente no painel | `make security SONAR_PASSWORD=<palavra-passe atual>`, ou `make clean-sonar` para recriar o servidor |
| `Connection refused` nos primeiros testes de `make test-stg` | A porta local do *port-forward* abria antes de o túnel até ao *pod* responder | Corrigido: antes do primeiro teste, `tests/conftest.py` espera (até 120 s) que o site e as APIs respondam por HTTP, e os endereços usam `127.0.0.1`. Se o tempo esgotar, a mensagem indica o serviço em falta: confirmar os *pods* com `kubectl get pods -n staging` |
| `the kubelet has no cluster DNS set` | Um `microk8s disable dns` (usado por versões anteriores do `make clean`) retirou o DNS ao kubelet | Resolvido automaticamente: o `make` indica o DNS diretamente nos *pods*. O pipeline não faz este ajuste; no *runner*, o administrador repõe-no uma vez com `microk8s enable dns` |
| `permission denied ... docker.sock` | O utilizador não pertence ao grupo `docker` | `sudo usermod -aG docker $USER` e iniciar nova sessão (secção 3.3) |
| `ensurepip is not available` ao criar o `.venv` | Falta o módulo `venv` do Python | `sudo apt install python3-venv` |
| A máquina fica sem memória | Vários ambientes ao mesmo tempo (DEV, STG, monitorização, SonarQube) | Nenhum ambiente precisa de outro em cima: `make stop-dev` antes de STG, `make stop-stg stop-infra` antes de PRD; `make security` para o SonarQube no fim. Recomendam-se 8 GB |
| `forbidden: unable to create new content in namespace ... because it is being terminated` | Uma limpeza anterior deixou o *namespace* a meio da remoção (por exemplo, sem rede no cluster, os *pods* e os volumes não terminam) | Resolvido automaticamente: antes de instalar, `make run-stg` e `make run-prd` esperam que o *namespace* desapareça e, se ficar preso, forçam a saída dos *pods* e dos volumes |
| `[sudo] password for ...` | O `make` vai ligar ou parar o MicroK8s; as linhas anteriores mostram o comando (`sudo microk8s start` ou `stop`) e explicam porquê | Introduzir a palavra-passe do utilizador. Com o MicroK8s ligado, não aparece |
| `waiting: Kubernetes controllers` durante vários minutos, logo depois de ligar o MicroK8s | Numa máquina lenta, os controladores do Kubernetes demoram a voltar a funcionar depois do arranque | Normal: o `make` espera por eles (até 600 s) antes de renovar a rede, e mostra o progresso |
| `still copying (... this step is limited by the disk speed)` durante vários minutos | Primeira cópia de uma imagem para o cluster num disco lento (por exemplo, disco virtual do VirtualBox) | Só acontece na primeira cópia de cada imagem: as seguintes são saltadas. No VirtualBox, ativar *Use Host I/O Cache* no controlador do disco pode ajudar |
| `cpu: <unknown>/70%` no HPA | O `metrics-server` ainda está a arrancar (o `make` não espera por ele) | Normal: o HPA mantém 1 réplica e começa a medir quando o `metrics-server` ficar pronto |
| `plugin type="calico" failed (add): ... connection is unauthorized: Unauthorized` e *pods* presos em `ContainerCreating` | O *token* que a rede do cluster (Calico) usa expirou: MicroK8s instalado há muito tempo, VM restaurada de um *snapshot* ou relógio desacertado | Resolvido automaticamente: `make run-stg` deteta o erro, reinicia o `calico-node` (que gera um *token* novo) e continua. `make run-prd` faz o mesmo |
| `... not ready after 600 s` ao preparar o cluster | A rede, o DNS ou o armazenamento não arranca (falta de recursos, ou sem Internet para descarregar as imagens) | O comando mostra o estado do nó, os *pods* e os eventos de `kube-system`. Confirmar a hora da máquina (`timedatectl`); `microk8s inspect` gera o relatório completo |
| `is not in the microk8s group` | O utilizador não pertence ao grupo `microk8s` | `sudo usermod -aG microk8s $USER` e iniciar nova sessão (secção 3.3) |



---

## 10. Referência técnica

### 10.1 Dependências Python por ambiente

| Ficheiro | Ambiente | Conteúdo |
|---|---|---|
| `requirements-prd.txt` | STG e PRD | Apenas as dependências de execução. É o que é instalado nas imagens Docker de STG e PRD, sem OpenTelemetry |
| `service-*/requirements-tracing.txt` | DEV | OpenTelemetry. Instalado só nas imagens de DEV (`docker-compose.yml` constrói com `INSTALL_TRACING=true`) |
| `requirements-stg.txt` | STG | Módulos de teste e de análise (`pytest`, `httpx`, `pysonar`, `pip-audit`) para os testes de integração, *smoke* e de vulnerabilidades |
| `requirements-dev.txt` | DEV | Reúne os anteriores |

Cada serviço dispõe de `requirements-prd.txt` e `requirements-tracing.txt` (instalados pelo respetivo `Dockerfile`) e de `requirements-dev.txt`. As imagens usam como base o Alpine (`python:3.12-alpine3.24`), sem vulnerabilidades conhecidas, e o `pip` é removido depois de instalar as dependências. O ambiente virtual é criado com `python -m venv .venv` pelos comandos `build-dev` e `build-stg`.

As imagens são construídas com as dependências de produção, em `build-stg` ou `build-prd`, só com o Docker. Os módulos de teste permanecem no `.venv`, fora da imagem. `test-stg`, se os testes forem aprovados, promove a mesma imagem (`stg` → `main`) para PRD; `run-prd` carrega-a no cluster e inicia-a.

### 10.2 Testes

| Tipo | Ambiente | Localização | N.º |
|---|---|---|---|
| Unitários | DEV | `service-users/tests` | 27 |
| Unitários | DEV | `service-orders/tests` | 19 |
| Integração | STG | `tests/integration` | 12 |
| *Smoke* | STG | `tests/smoke` | 3 |
| Vulnerabilidades (pip-audit e Trivy) | `make security` (só Docker) e pipeline | `tests/security` | 8 |
| **Total** | | | **65** |

Os testes de vulnerabilidades não precisam do ambiente a correr: analisam o código, as dependências e as imagens. Nenhuma vulnerabilidade é ignorada (o projeto não tem `.trivyignore`), e qualquer vulnerabilidade HIGH ou CRITICAL faz falhar o comando.

| Comando | Ferramentas | Incluído em |
|---|---|---|
| `make security-pip-audit` | pip-audit às dependências Python de cada serviço | `make security` |
| `make security-trivy` | Trivy às mesmas dependências, com a base de dados do Trivy | `make security` |
| `make sonar` | SonarQube ao código Python | `make security` |
| `make security-images` | Trivy às imagens construídas (`stg` e `main`); salta se ainda não houver imagens | `make security` |
| `make security` | Todos os anteriores. Só precisa do Docker: não é preciso nenhum ambiente nem o cluster em cima. Está separado dos testes unitários (`make test-dev`) e de integração (`make test-stg`) | Pipeline |

`make security` apaga os relatórios anteriores, corre todas as ferramentas, mesmo que uma falhe, e termina com um resumo (`✓`/`✗` por ferramenta) e a lista dos relatórios. Cada ferramenta grava o seu ficheiro em `tests/security/reports/`:

| Ferramenta | Relatório |
|---|---|
| pip-audit | `pip-audit_<serviço>_<ficheiro de dependências>.txt` |
| Trivy (dependências) | `trivy_dependencies.txt` |
| Trivy (imagens) | `trivy_image_<imagem>.txt` |
| SonarQube | `sonarqube.txt` |

Os resultados atuais e as vulnerabilidades corrigidas estão documentados em [`tests/security/RESULTADOS.md`](tests/security/RESULTADOS.md): 0 vulnerabilidades nas dependências e nas imagens, e 0 *issues* no SonarQube.

O SonarQube corre em Docker (serviço `sonarqube` do `docker-compose.yml`, no *profile* `sonar`, que o `make run-dev` não arranca), com a memória limitada a cerca de 1,5 GB. Aplica o *quality gate* **Security**, que falha com qualquer problema de segurança no código, e é parado no fim da análise. Em STG não corre, porque o código é o mesmo que já foi analisado em DEV e o servidor não cabe em memória ao lado do cluster. Uma linha assinalada com `# NOSONAR` é excluída da análise, o que se aplica apenas à opção `--insecure` de `scripts/demo.py` (certificado autoassinado de PRD). `make sonar-up` abre o painel e `make clean-sonar` remove o servidor.

### 10.3 Pipeline de entrega contínua

O pipeline (`.github/workflows/pipeline.yml`, GitHub Actions) promove o código entre os ramos `dev`, `stg` e `main`. Basta fazer *push* para `dev`: se tudo passar, o resto é automático até à aprovação de PRD.

| Ramo | Etapas |
|---|---|
| `dev` | Testes de vulnerabilidades (pip-audit, Trivy e SonarQube; relatórios guardados como artefacto) → construção e publicação das imagens → testes unitários → *deploy* em DEV → **promoção automática para `stg`** |
| `stg` | Testes de vulnerabilidades → construção e publicação → testes de integração → *deploy* em STG → testes de integração e *smoke* contra o cluster → preparação de PRD (Ingress controller e certificado TLS) → **promoção automática para `main`** |
| `main` | Testes de vulnerabilidades → promoção da imagem de STG (a do mesmo *commit*), sem nova construção → **aprovação manual** → verificação dos pré-requisitos preparados em STG → *deploy* em PRD com HTTPS → verificação dos *health-checks* |

A análise, a construção e os testes decorrem na infraestrutura do GitHub. Os *deploys* são executados por um *runner self-hosted*, instalado na máquina que aloja o Docker e o MicroK8s. As imagens são publicadas no GitHub Container Registry. A limpeza dos ambientes é desencadeada manualmente (`.github/workflows/cleanup.yml`).

**Promoção automática.** No fim de `dev` e de `stg`, `scripts/promote-branch.sh` leva o *commit* validado para o ramo seguinte e arranca o respetivo pipeline. Usa apenas o `GITHUB_TOKEN` do próprio pipeline, sem *tokens* adicionais.

- Se uma etapa falhar, a promoção não corre e os ramos seguintes não mudam.
- `main` só avança para o *commit* exato que passou em STG. Se tiver *commits* que não estão em `stg`, ou se houver conflito entre `dev` e `stg`, o pipeline para e indica o que fazer.
- Não é preciso fazer *push* para `stg` nem para `main`. Se for feito ao mesmo tempo que para `dev`, `main` pode correr antes de STG terminar: nesse caso, falha por não encontrar a imagem e deve ser repetido no fim.
- O *runner self-hosted* tem de estar ligado: sem ele, os *deploys* (e a promoção) ficam em espera.

#### Configuração do *runner self-hosted* (uma única vez, por máquina)

O *runner* só precisa dos grupos `docker` e `microk8s`: nenhum passo do pipeline usa `sudo`, desde que o MicroK8s esteja ligado.

1. Instalar o *runner* ([instruções do GitHub](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/adding-self-hosted-runners)) com o mesmo utilizador que pertence aos grupos `docker` e `microk8s` (secção 3.3).
2. Manter o MicroK8s ligado (arranca com a máquina). O pipeline não tem terminal para pedir a palavra-passe: se o encontrar parado, falha e indica `sudo microk8s start`.
3. Criar no repositório (*Settings → Environments*) os *environments* `dev`, `staging`, `production` (com aprovação manual) e `production-postdeploy`, com estes *secrets*:

   | *Environment* | *Secrets* | Para quê |
   |---|---|---|
   | `staging` | `GHCR_PULL_TOKEN_STG`, `AUTH_JWT_SECRET_STG`, `AUTH_ADMIN_PASSWORD_STG`, `GRAFANA_ADMIN_PASSWORD_STG` | Descarregar as imagens do GHCR (*token* com `read:packages`), autenticação da aplicação e palavra-passe do Grafana |
   | `production` | `GHCR_PULL_TOKEN_PRD`, `AUTH_JWT_SECRET_PRD`, `AUTH_ADMIN_PASSWORD_PRD`, `POSTGRES_PASSWORD_PRD` | Os três primeiros, iguais aos de STG, para PRD; o último é a palavra-passe da base de dados |

   `POSTGRES_PASSWORD_PRD` só pode ter letras, algarismos e `. _ ~ -` (por exemplo, o resultado de `openssl rand -hex 24`). Pode ser criado ou alterado com dados já existentes: no *deploy* seguinte, o PostgreSQL reinicia e passa a usar a nova palavra-passe, sem perda de dados. Sem este *secret*, PRD usa a palavra-passe de exemplo de `helm/values-production.yaml` e o pipeline mostra um aviso.

   A variável `PRD_HOST` é opcional (por omissão `projeto-final.localhost`); qualquer outro nome tem de ser resolvido pelo DNS da rede. As imagens são publicadas em `ghcr.io/kunami264/projeto-final-devops`. Num *fork*, o dono `kunami264` tem de ser substituído em `helm/values.yaml`, `helm/values-production.yaml`, no `--docker-username` do `pipeline.yml` e, para os comandos `make`, em `IMAGE_REPO` (`make run-prd IMAGE_REPO=ghcr.io/<dono>/projeto-final-devops`).

### 10.4 API

Todos os pedidos incluem um *token* no cabeçalho `Authorization: Bearer <token>`. Em DEV e STG, cada serviço disponibiliza documentação interativa em `/docs` (por exemplo, <http://localhost:8002/docs>); o comando `make token-dev` devolve um *token* para utilização nessa página.

| Operação | Pedido | Permissão | Resposta |
|---|---|---|---|
| Login | `POST /auth/token` `{username, password}` | — | 200 (`access_token`) / 401 |
| Listar clientes | `GET /users` | `users:read` | 200 |
| Consultar cliente | `GET /users/{id}` | `users:read` | 200 / 404 |
| Criar cliente | `POST /users` `{name, email}` | `users:write` | 201 / 409 / 422 |
| Editar cliente | `PUT /users/{id}` `{name, email}` | `users:write` | 200 / 404 / 409 / 422 |
| Apagar cliente | `DELETE /users/{id}` | `users:write` | 204 / 404 |
| Listar encomendas | `GET /orders` | `orders:read` | 200 |
| Consultar encomenda | `GET /orders/{id}` | `orders:read` | 200 / 404 |
| Criar encomenda | `POST /orders` `{user_id, item, quantity}` | `orders:write` | 200 / 404 / 422 |
| Editar encomenda | `PUT /orders/{id}` `{item, quantity}` | `orders:write` | 200 / 404 / 422 |
| Apagar encomenda | `DELETE /orders/{id}` | `orders:write` | 204 / 404 |

Exemplo em DEV (em PRD, os três endereços são substituídos por `https://projeto-final.localhost`):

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
  -H "Content-Type: application/json" -d '{"user_id": 1, "item": "Teclado", "quantity": 2}'
```

### 10.5 Parametrização

As variáveis do `Makefile` podem ser definidas na linha de comandos, sem alterar o ficheiro:

| Variável | Valor por omissão | Exemplo |
|---|---|---|
| `PYTHON` | `python3.12`, se existir; caso contrário `python3` | `make build-dev PYTHON=python3.13` |
| `PRD_HOST` | `projeto-final.localhost` | `make run-prd PRD_HOST=encomendas.empresa.pt` (o nome tem de existir no DNS da rede) |
| `INGRESS_CLASS`, `INGRESS_NS` | `projeto-final`, `ingress` (MicroK8s) | Para outro *Ingress controller* |

### 10.6 Estrutura do repositório

```text
├── .github/workflows/      pipeline.yml (CI/CD) · e2e-x86.yml (teste em x86_64) · cleanup.yml (limpeza manual)
├── web/                    site de gestão: static/ · nginx.conf.template · Dockerfile
├── service-users/          app/ · tests/ · Dockerfile · requirements-prd.txt · requirements-tracing.txt · requirements-dev.txt
├── service-orders/         app/ · tests/ · Dockerfile · requirements-prd.txt · requirements-tracing.txt · requirements-dev.txt
├── tests/                  integration/ · smoke/ · security/ (vulnerabilidades e RESULTADOS.md)
├── helm/                   chart único · values-staging.yaml · values-production.yaml
├── k8s/                    observability/ (Prometheus e Grafana de STG) · ingress/ (Ingress NGINX de PRD, versão fixa)
├── scripts/                microk8s.sh (prepara e limpa o cluster; só ligar e parar usam sudo) · progress.sh (progresso das esperas) · promote-branch.sh (promoção automática entre ramos, no pipeline)
│                           build-images.sh (build em paralelo) · trivy-db.sh (base de dados do Trivy, no pipeline)
│                           demo.py · get_token.py
├── docs/                   passo-8.md · HLD de PRD (20261110-HLDProjetoFinal-DevOps.drawio.png), de DEV e de STG
│   ├── Fotos/              capturas de ecrã de cada passo da execução
│   └── shell_ouput/        registos dos comandos em DEV, STG, PRD e limpeza (de uma versão anterior, que ainda usava sudo)
├── docker-compose.yml      ambiente DEV · SonarQube (profile sonar)
├── sonar-project.properties  configuração da análise SonarQube
├── requirements-prd.txt    dependências de execução
├── requirements-stg.txt    módulos de teste e de análise
├── requirements-dev.txt    conjunto dos anteriores
├── Makefile                ponto de entrada
└── README.md               instalação, utilização e manutenção
```

---

## 11. Considerações para utilização em produção real

A configuração entregue destina-se a demonstração e avaliação. Antes de uma utilização com dados reais, recomenda-se:

- **Credenciais** — substituir as credenciais de demonstração (`admin` / `admin`) do site e do Grafana, bem como os segredos de exemplo em `helm/values-*.yaml` (`auth.jwtSecret`, `auth.adminPassword`, `postgres.credentials.password`). No pipeline, estes valores vêm dos *Secrets* `AUTH_JWT_SECRET_STG/PRD`, `AUTH_ADMIN_PASSWORD_STG/PRD` e `POSTGRES_PASSWORD_PRD` dos *Environments* do GitHub.
- **Certificado** — substituir o certificado autoassinado por um emitido por uma autoridade de certificação; o *chart* suporta cert-manager (`ingress.tls.certManager` em `helm/values-production.yaml`).
- **Contas e perfis** — a plataforma tem uma única conta (definida por configuração), com permissão de leitura e escrita. Para várias pessoas com perfis diferentes, as contas passariam para a base de dados (com a password guardada em *hash*) ou para um servidor de identidade dedicado (por exemplo o Keycloak), à custa de mais recursos.
- **Ingress** — a versão do Ingress NGINX está fixa em `k8s/ingress/ingress-nginx.yaml` e não se atualiza sozinha. O projeto *ingress-nginx* deixou de ser mantido em março de 2026: em produção real, migrar para um controlador com suporte.
- **Login** — acrescentar limitação de tentativas no `/auth/token` (por exemplo no Ingress) contra ataques de força bruta.
- **Infraestrutura** — o cluster utilizado tem um único nó; a alta disponibilidade efetiva exige vários nós e cópias de segurança da base de dados.
