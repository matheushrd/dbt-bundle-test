# 📘 Guia de Execução e Operação — Pipeline Bakehouse (dbt + DABs)

Este documento é a documentação oficial "How-To" do projeto. Ele descreve a arquitetura do pipeline em camadas medalhão, os fluxos de execução e todos os comandos necessários para implantar, operar, testar e realizar reprocessamentos (totais e parciais) via **Databricks Asset Bundles (DABs)** e **dbt CLI**.

---

## 📐 Arquitetura e Fluxogramas (Mermaid)

### 1. Arquitetura da Pipeline (Medalhão & AI/BI)

```mermaid
flowchart TD
    subgraph ReadOnlySource["Fonte de Dados (Read-Only)"]
        bakehouse["samples.bakehouse<br/>(sales_transactions, sales_customers,<br/>sales_franchises, sales_suppliers, media_customer_reviews)"]
    end

    subgraph Bronze["Camada Bronze (Raw Ingestion)"]
        b_tx["bronze.transactions<br/>(Incremental / Merge)"]
        b_cust["bronze.customers"]
        b_fran["bronze.franchises"]
        b_supp["bronze.suppliers"]
        b_rev["bronze.reviews"]
    end

    subgraph Silver["Camada Silver (Cleaned & Conformed)"]
        s_tx["silver.transactions<br/>(Incremental / Merge)"]
        s_cust["silver.customers"]
        s_fran["silver.franchises"]
        s_rev["silver.reviews_sentiment<br/>(Incremental + ai_analyze_sentiment)"]
    end

    subgraph Gold["Camada Gold (Marts de BI)"]
        g_daily["gold.daily_sales_by_franchise<br/>(Incremental / Merge)"]
        g_prod["gold.sales_by_product"]
        g_perf["gold.franchise_performance"]
        g_country["gold.sales_by_country"]
        g_cust["gold.top_customers"]
        g_sent["gold.sentiment_by_franchise"]
    end

    subgraph BI["Camada de Visualização"]
        dash["Dashboard AI/BI (Lakeview)<br/>Bakehouse Overview"]
    end

    bakehouse --> b_tx & b_cust & b_fran & b_supp & b_rev
    b_tx --> s_tx
    b_cust --> s_cust
    b_fran --> s_fran
    b_rev --> s_rev

    s_tx & s_fran & s_cust --> g_daily & g_prod & g_perf & g_country & g_cust
    s_rev & s_fran --> g_sent

    g_daily & g_prod & g_perf & g_country & g_sent & s_tx --> dash
```

---

### 2. Tomada de Decisão do Tipo de Execução

```mermaid
flowchart TD
    Start([Novo Disparo de Carga]) --> CheckType{Qual o objetivo da execução?}
    
    CheckType -- "Rotina diária regular" --> Inc[Carga Incremental Padrão]
    CheckType -- "Regra de negócio alterada / Refatoração" --> Full[Reprocessamento Total - Full Refresh]
    CheckType -- "Re-ingestão de período específico" --> Backfill[Reprocessamento Parcial - Backfill]

    Inc --> CmdInc["databricks bundle run dbt-bundle-test_job -t dev --profile &lt;PROFILE&gt;"]
    Full --> CmdFull["databricks bundle run dbt-bundle-test_job -t dev --profile &lt;PROFILE&gt;<br/>--params '{&quot;dbt_flags&quot;: &quot;--full-refresh&quot;}'"]
    Backfill --> CmdBackfill["databricks bundle run dbt-bundle-test_job -t dev --profile &lt;PROFILE&gt;<br/>--params '{&quot;start_date&quot;: &quot;YYYY-MM-DD&quot;}'"]

    CmdInc --> RunDbt1["Processa apenas registros novos desde o último timestamp em {{ this }}"]
    CmdFull --> RunDbt2["Ignora {{ is_incremental() }} e recria tabelas do zero"]
    CmdBackfill --> RunDbt3["Filtra e recompõe dados a partir da start_date informada"]

    RunDbt1 & RunDbt2 & RunDbt3 --> RunTests["Executa dbt test (50+ verificações)"]
    RunTests --> Finish([Atualização concluída no Unity Catalog])
```

---

### 3. Workflow de Implantação (Deployment Flow)

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Desenvolvedor / CI-CD
    participant DABs as Databricks CLI (DABs)
    participant UC as Unity Catalog (bakehouse_dev / bakehouse_prod)
    participant Job as Databricks Workflows (Job)
    participant Dash as Dashboard AI/BI (Lakeview)

    Dev->>DABs: databricks bundle validate -t dev --profile <PROFILE>
    DABs-->>Dev: Validation OK!
    Dev->>DABs: databricks bundle deploy -t dev --profile <PROFILE>
    DABs->>UC: Garante que os arquivos do dbt estejam sincronizados
    DABs->>Job: Atualiza definição da Task e parâmetros (dbt_flags, start_date)
    DABs->>Dash: Atualiza especificação do Dashboard AI/BI (bakehouse.lvdash.json)
    DABs-->>Dev: Deployment complete!
```

---

## 🛠️ Guia Prático de Comandos ("How-To")

### 1. Autenticação e Configuração

Garantir que a CLI do Databricks está autenticada com o perfil correto antes de qualquer operação.

```bash
# Listar perfis de autenticação disponíveis
databricks auth profiles

# Testar conexão do perfil ativo
databricks current-user me --profile <PROFILE>
```

---

### 2. Validação e Deploy do Bundle (DABs)

Comandos para validar e publicar recursos (Jobs, Dashboards, scripts dbt) nos ambientes configurados (`dev` e `prod`).

```bash
# Validar sintaxe e integridade do arquivo databricks.yml
databricks bundle validate -t dev --profile <PROFILE>

# Deploy completo no ambiente de Desenvolvimento (catálogo: bakehouse_dev)
databricks bundle deploy -t dev --profile <PROFILE>

# Deploy completo no ambiente de Produção (catálogo: bakehouse_prod)
databricks bundle deploy -t prod --profile <PROFILE>

# Deploy forçado (sobrescreve rascunhos remotos do dashboard em caso de conflito)
databricks bundle deploy -t dev --profile <PROFILE> --force

# Deploy seletivo (atualiza apenas a definição do Job ou do Dashboard)
databricks bundle deploy -t dev --profile <PROFILE> --select jobs.dbt-bundle-test_job
databricks bundle deploy -t dev --profile <PROFILE> --select dashboards.bakehouse_overview
```

---

### 3. Execução de Workflows e Reprocessamentos Dinâmicos

O job do projeto (`dbt-bundle-test_job`) suporta parâmetros dinâmicos para alternar entre cargas incrementais, reprocessamentos totais ou parciais.

#### 3.1 Carga Incremental Padrão (Rotina Diária)
Executa a esteira regular (`dbt deps` → `dbt seed` → `dbt run` incremental → `dbt test`).

```bash
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE>
```

#### 3.2 Reprocessamento Total (Full Refresh)
Ignora os blocos incrementais e recria todas as tabelas do zero. Útil quando regras de negócio ou tipos de dados são alterados no histórico.

```bash
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE> --params '{"dbt_flags": "--full-refresh"}'
```

#### 3.3 Reprocessamento Parcial por Janela de Data (Backfill)
Reprocessa apenas dados a partir de uma data específica (`YYYY-MM-DD`), preservando o histórico anterior.

```bash
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE> --params '{"start_date": "2024-05-01"}'
```

#### 3.4 Reprocessamento Combinado
Permite passar múltiplos parâmetros simultaneamente:

```bash
databricks bundle run dbt-bundle-test_job -t dev --profile <PROFILE> --params '{"dbt_flags": "--full-refresh", "start_date": "2024-05-01"}'
```

---

### 4. Execução Direta via dbt CLI (Desenvolvimento Local)

Para execuções locais ou depuração ad-hoc diretamente pela CLI do dbt.

```bash
# Instalar dependências de pacotes dbt (dbt_utils)
dbt deps --target=dev

# Executar todas as tabelas (Modo Incremental)
dbt run --target=dev --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold}"

# Executar todas as tabelas (Full Refresh)
dbt run --target=dev --full-refresh --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold}"

# Executar apenas um modelo específico (ex: silver_transactions)
dbt run --target=dev --select silver_transactions --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold}"

# Executar backfill em um modelo específico
dbt run --target=dev --select silver_transactions --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold, start_date: '2024-05-01'}"

# Executar a suíte completa de testes de qualidade (50+ testes)
dbt test --target=dev --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold}"

# Executar apenas testes de um modelo específico
dbt test --target=dev --select silver_transactions --vars "{medallion_catalog: bakehouse_dev, bronze_schema: bronze, silver_schema: silver, gold_schema: gold}"
```

---

### 5. Consultas de Validação e Auditoria SQL

Consultas SQL ad-hoc para validar os dados materializados no Databricks SQL Warehouse.

```bash
# Verificar contagem de linhas em uma tabela da camada Gold
databricks experimental aitools tools query "SELECT count(*) FROM bakehouse_dev.gold.daily_sales_by_franchise" --profile <PROFILE>

# Conferir métricas consolidadas dos KPIs
databricks experimental aitools tools query "SELECT round(sum(revenue),2) AS total_revenue, sum(orders) AS total_orders, round(sum(revenue)/sum(orders),2) AS avg_ticket FROM bakehouse_dev.gold.sales_by_country" --profile <PROFILE>
```

---

### 6. Monitoramento de Jobs

Comandos para acompanhar o status e inspecionar execuções no Databricks.

```bash
# Listar as últimas execuções do Job
databricks jobs list-runs --job-id 32076926523207 --profile <PROFILE> --limit 5

# Detalhar o estado de uma execução específica pelo Run ID
databricks jobs get-run <RUN_ID> --profile <PROFILE>
```
