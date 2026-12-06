# UBCEA Infrastructure

Centralized infrastructure configuration and automation for the UBC Esports Association. This repository manages shared server infrastructure outside the scope of individual applications, keeping deployments reproducible, observable, and version-controlled.

## Infrastructure Topology

```mermaid
%%{init: {"flowchart": {"curve": "stepBefore", "nodeSpacing": 30, "rankSpacing": 45}}}%%
flowchart TD
    GitHub("GitHub Repository")
    Deploy("Actions + Ansible")

    GitHub --- Deploy

    subgraph VPS["UBCEA VPS"]
        direction TB

        Caddy("Caddy")

        Website("Website")
        Memberships("Memberships")
        Apps("Other Apps")

        Alloy("Grafana Alloy")
        Backups("Database Backups")

        Caddy --- Website & Memberships & Apps

        Website & Memberships & Apps --- Alloy
        Memberships & Apps --- Backups
    end

    Deploy --- Caddy

    Alloy --- Grafana("Grafana<br/>Logs & Metrics")
    Backups --- R2("Cloudflare R2<br/>Encrypted Backups")

    classDef deploy fill:#292d34,stroke:#64748b,color:#f1f5f9
    classDef network fill:#20382a,stroke:#22c55e,color:#f1f5f9
    classDef app fill:#202e40,stroke:#3b82f6,color:#f1f5f9
    classDef monitoring fill:#3d3020,stroke:#f59e0b,color:#f1f5f9
    classDef storage fill:#35273e,stroke:#a855f7,color:#f1f5f9

    class GitHub,Deploy deploy
    class Caddy network
    class Website,Memberships,Apps app
    class Alloy,Grafana monitoring
    class Backups,R2 storage

    style VPS fill:transparent,stroke:#64748b,stroke-width:2px,stroke-dasharray:6 5
    linkStyle default stroke:#888888,stroke-width:1.5px
```

## Repository Structure

| Directory | Purpose |
| --- | --- |
| [`.github/workflows/`](.github/workflows/) | Infrastructure CI/CD |
| [`ansible/`](ansible/) | Server configuration and automated deployment |
| [`networking/caddy/`](networking/caddy/) | Reverse proxy and routing configuration |
| [`networking/ssh/`](networking/ssh/) | SSH hardening configuration |
| [`alloy/`](alloy/) | Logs and metrics collection |
| [`grafana/dashboards/`](grafana/dashboards/) | Infrastructure and application dashboards |
| [`backups/postgres/`](backups/postgres/) | Automated encrypted PostgreSQL backups and restoration |

## Operations

Infrastructure changes are validated through GitHub Actions and deployed with Ansible following successful CI on `main`.

- [Infrastructure setup and deployment](ansible/README.md)
- [Database backups and disaster recovery](backups/postgres/README.md)
