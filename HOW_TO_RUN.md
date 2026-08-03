# 📘 Guia de Execução e Operação — Pipeline Bakehouse (Terraform + DABs + dbt + MCP Server)

Este documento é a documentação oficial "How-To" do projeto. Ele descreve a arquitetura do pipeline em camadas medalhão, a separação de responsabilidades (Infraestrutura via **Terraform**, Orquestração via **Databricks Asset Bundles / DABs**, Transformação via **dbt** e Serviços de IA via **MCP Server**), os fluxos de CI/CD no GitHub Actions e todos os comandos necessários para implantar, operar e testar o projeto.

---

## 📐 Arquitetura e Fluxogramas (Mermaid)

### 1. Separação de Responsabilidades (Stack Tecnológica)

```mermaid
flowchart TD
    subgraph IaC["Camada 1: Infraestrutura & Governança (Terraform)"]
        tf_cat["Unity Catalog (bakehouse_dev / bakehouse_prod)"]
        tf_sch["Schemas (bronze, silver, gold)"]
        tf_wh["SQL Warehouse Serverless (sql-warehouse-bakehouse-*)"]
        tf_grants["Permissões & Grants (RBAC)"]
    end

    subgraph DABs["Camada 2: Aplicação & Workflows (DABs)"]
        dab_job["Databricks Job (dbt-bundle-test_job)"]
        dab_dash["Dashboard AI/BI (bakehouse_overview)"]
        dab_app["Databricks App (mcp-gold-analytics)"]
    end

    subgraph DBT["Camada 3: Transformação de Dados (dbt)"]
        dbt_bronze["Bronze: Raw Ingestion (Incremental)"]
        dbt_silver["Silver: Cleaned & Enriched (Incremental + AI)"]
        dbt_gold["Gold: BI Ready Marts"]
    end

    subgraph MCP["Camada 4: AI & Servidor MCP (FastMCP + Guardrails)"]
        mcp_in["Filtro de Entrada (Prompt Injection + Presidio PII)"]
        mcp_tools["Tools FastMCP (get_daily_sales, get_sales_by_product, etc.)"]
        mcp_out["Filtro de Saída (Sanitização Residual PII)"]
    end

    tf_cat --> tf_sch --> tf_grants
    tf_wh --> dab_dash & mcp_tools
    dab_job --> DBT
    dab_app --> MCP
    mcp_in --> mcp_tools --> mcp_out
```

---

### 2. Fluxo de Execução Segura do MCP Server

```mermaid
sequenceDiagram
    autonumber
    actor Client as Agente / Cliente MCP
    participant GuardIn as Guardrails de Entrada (Regex + Presidio)
    participant FastMCP as Servidor FastMCP (Databricks App)
    participant UC as Databricks SQL Warehouse (Gold Layer)
    participant GuardOut as Guardrails de Saída (Presidio PII)

    Client->>GuardIn: Chamada de Tool MCP + Parâmetros
    GuardIn->>GuardIn: Valida Prompt Injection & Anonymiza PII no Prompt
    GuardIn->>FastMCP: Encaminha parâmetros limpos
    FastMCP->>UC: Consulta SQL Parametrizada (bakehouse_<env>.gold.*)
    UC-->>FastMCP: Retorna Dataset Agregado
    FastMCP->>GuardOut: Envia resultado bruto em texto
    GuardOut->>GuardOut: Mascara PII residual no texto
    GuardOut-->>Client: Resposta final segura
```

---

### 3. Workflow de CI/CD e Promoção de Ambientes

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Desenvolvedor
    participant PR_Dev as PR para 'develop'
    participant GH_Dev as GitHub Actions (Pipeline DEV)
    participant PR_Prod as PR de 'develop' -> 'master'
    participant GH_Prod as GitHub Actions (Pipeline PROD)
    participant Databricks as Databricks Workspace

    Dev->>PR_Dev: Abre Pull Request apontando para 'develop'
    PR_Dev->>GH_Dev: Dispara Terraform Plan (dev) + DABs Validate (dev)
    Dev->>PR_Dev: Merge no PR
    GH_Dev->>Databricks: Dispara Terraform Apply (inventories/dev) + DABs Deploy (dev)

    Dev->>PR_Prod: Abre Pull Request de 'develop' para 'master'
    PR_Prod->>GH_Prod: Dispara Terraform Plan (prod) + DABs Validate (prod)
    Dev->>PR_Prod: Merge no PR
    GH_Prod->>Databricks: Dispara Terraform Apply (inventories/prod) + DABs Deploy (prod)
```

---

## 📂 Estrutura do Projeto (Terraform + DABs + MCP Server)

```text
dbt-bundle-test/
├── apps/
│   └── mcp-server/               # Servidor MCP em Python (FastMCP)
│       ├── app.py                # Implementação das Tools + Guardrails (Presidio & Regex)
│       └── requirements.txt      # Dependências (fastmcp, databricks-sql-connector, presidio, etc.)
├── resources/
│   ├── dbt-bundle-test.job.yml   # Definição do Databricks Job (dbt)
│   └── mcp_server_app.yml        # Definição do Databricks App (MCP Server)
├── terraform/
│   ├── modules/
│   │   └── platform/             # Módulo base (Catálogo, Schemas, Grants, SQL Warehouse)
│   └── inventories/
│       ├── dev/                  # Inventário de Desenvolvimento (bakehouse_dev)
│       └── prod/                 # Inventário de Produção (bakehouse_prod)
├── databricks.yml                # Configuração do DABs Bundle
└── .github/
    └── workflows/
        └── databricks-ci-cd.yml # Pipeline de CI/CD automatizada
```

---

## 🛡️ Guardrails de Segurança do MCP Server

| Camada | Tecnologia | Função de Proteção |
| :--- | :--- | :--- |
| **Entrada (Prompt Injection)** | **Regex Pattern Engine** | Detecta e bloqueia tentativas de *override* de instruções de sistema, listagem de schemas internos e comandos destrutivos. |
| **Entrada (PII)** | **Microsoft Presidio Analyzer + Anonymizer** | Detecta e anonimiza CPFs, telefones, cartões de crédito e emails recebidos nos prompts dos usuários antes de processar. |
| **Execução de Queries** | **Databricks SQL Connector (Prepared Statements)** | Executa apenas queries SQL pré-definidas e parametrizadas com *bind variables*, eliminando qualquer risco de SQL Injection. |
| **Dados Origem** | **Unity Catalog (Camada Gold)** | Acesso restrito a tabelas agregadas (`gold.*`) via Service Principal com privilégios mínimos de leitura (`SELECT`). |
| **Saída (PII Residual)** | **Microsoft Presidio Anonymizer** | Intercepta as respostas das consultas antes de entregar ao cliente MCP para garantir que nenhum dado pessoal sensível seja exposto. |

---

## 🛠️ Guia Prático de Comandos ("How-To")

### 1. Provisionamento de Infraestrutura via Terraform

#### Ambiente de Desenvolvimento (`dev`):
```bash
cd terraform/inventories/dev
terraform init
terraform plan
terraform apply
```

#### Ambiente de Produção (`prod`):
```bash
cd terraform/inventories/prod
terraform init
terraform plan
terraform apply
```

---

### 2. Deploy da Aplicação via DABs (Databricks Asset Bundles)

O DABs realiza o deploy unificado dos Jobs dbt, Dashboards AI/BI e da **Databricks App do MCP Server**:

```bash
# Validar sintaxe dos recursos no ambiente dev
databricks bundle validate -t dev --profile <PROFILE>

# Deploy completo em Desenvolvimento (Jobs, Dashboards e MCP App)
databricks bundle deploy -t dev --profile <PROFILE>

# Deploy completo em Produção
databricks bundle deploy -t prod --profile <PROFILE>
```

---

### 3. Teste e Execução Local do MCP Server

Você pode rodar o MCP Server localmente para testes e depuração:

```bash
# 1. Instalar dependências
pip install -r apps/mcp-server/requirements.txt

# 2. Configurar variáveis de ambiente da workspace
export DATABRICKS_HOST="https://dbc-2a51bbea-05c9.cloud.databricks.com"
export DATABRICKS_HTTP_PATH="/sql/1.0/warehouses/34fe496b3eb8dd5d"
export DATABRICKS_TOKEN="<SEU_TOKEN_PAT>"

# 3. Iniciar o servidor MCP em modo SSE/Dev
python apps/mcp-server/app.py
```

---

### 4. Execução de Workflows dbt via DABs

```bash
# Carga Incremental Padrão
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE>

# Reprocessamento Total (Full Refresh)
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE> --params '{"dbt_flags": "--full-refresh"}'

# Backfill por Janela de Data
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE> --params '{"start_date": "2024-05-01"}'
```
