# Curso Azure Functions - Projeto Orgânico

Projeto de e-commerce com Azure Functions e Cosmos DB.

## Pré-requisitos

- .NET SDK 8.0
- Azure Functions Core Tools
- Terraform
- Azure CLI

## Deploy da Infraestrutura

Para provisionar os recursos no Azure usando Terraform:

```bash
terraform apply
```

## Deploy da Function App

Para publicar a Function App no Azure:

```bash
cd Aula01/Organico.FunctionApp
func azure functionapp publish organicofunctionapp1234
```

## Executar o Projeto Localmente

### Build e execução da aplicação web:

```bash
dotnet build
dotnet run --project Organico/Organico.csproj
```

### Executar as Azure Functions localmente:

```bash
cd Aula01/Organico.FunctionApp
func start
```

## Comandos Úteis

### Listar functions publicadas com suas keys:

```bash
func azure functionapp list-functions organicofunctionapp1234 --show-keys
```

### Obter a default function key via Azure CLI:

```bash
az functionapp keys list --name organicofunctionapp1234 --resource-group curso-azure-functions --query "functionKeys.default" -o tsv
```

## Estrutura do Projeto

- **Organico**: Aplicação web ASP.NET Core
- **Organico.FunctionApp**: Azure Functions em C#
- **Organico.JS**: Azure Functions em JavaScript/Node.js
- **Organico.Library**: Biblioteca compartilhada com modelos e clientes Cosmos DB
