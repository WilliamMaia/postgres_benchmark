# 🚀 BENCHMARK POSTGRESQL UNIFICADO

## Descrição
Script único para executar todos os tipos de benchmark PostgreSQL, substituindo múltiplos arquivos por uma solução flexível.

## Como Usar

### Sintaxe Básica
```bash
./benchmark.sh [modo] [duração]
```

### Modos Disponíveis

#### 1. Quick (Rápido) - Padrão
```bash
./benchmark.sh quick
./benchmark.sh quick 15    # 15 segundos por versão
```
- **Clientes**: 5
- **Duração**: 10s (ou personalizada)
- **Dataset**: 100k registros
- **Tempo total**: ~1 minuto

#### 2. Standard (Padrão)
```bash
./benchmark.sh standard
./benchmark.sh standard 45   # 45 segundos por versão
```
- **Clientes**: 10
- **Duração**: 30s (ou personalizada)
- **Dataset**: 200k registros
- **Tempo total**: ~2-3 minutos

#### 3. Intensive (Intensivo)
```bash
./benchmark.sh intensive
./benchmark.sh intensive 90  # 90 segundos por versão
```
- **Clientes**: 20
- **Duração**: 60s (ou personalizada)
- **Dataset**: 500k registros
- **Tempo total**: ~5-8 minutos
- **Inclui**: Teste de leitura + transações mistas

#### 4. Custom (Personalizado)
```bash
./benchmark.sh custom
```
- **Interativo**: Pergunta clientes, duração, escala
- **Flexível**: Configure conforme necessário

## Exemplos Práticos

### Teste rápido para desenvolvimento
```bash
./benchmark.sh quick
```

### Teste mais completo para análise
```bash
./benchmark.sh standard 20
```

### Benchmark completo para produção
```bash
./benchmark.sh intensive 120
```

### Configuração personalizada
```bash
./benchmark.sh custom
# Será solicitado:
# - Número de clientes: 15
# - Duração: 40
# - Escala: 3
```

## Arquivos Gerados

Todos os resultados são salvos na pasta `reports/`:

### Arquivo de Texto
- `reports/{modo}_benchmark_{timestamp}.txt`
- Contém resultados detalhados em texto

### Relatório HTML
- `reports/{modo}_benchmark_report_{timestamp}.html`
- Gráficos interativos com Chart.js
- Tabelas comparativas
- Análise de performance

## Relatórios HTML

Os relatórios incluem:
- 📊 **Gráfico TPS**: Barras comparativas
- ⏱️ **Gráfico Latência**: Linha temporal
- 📈 **Tabela Resumo**: Performance relativa
- 🔍 **Destaque**: Melhor performance em verde

## Substituição de Scripts Antigos

Este script unifica:
- ❌ `benchmark_super_rapido.sh` → ✅ `./benchmark.sh quick`
- ❌ `benchmark_com_resultados.sh` → ✅ `./benchmark.sh standard`
- ❌ `benchmark_io_intensivo.sh` → ✅ `./benchmark.sh intensive`
- ❌ `benchmark_async_io.sh` → ✅ `./benchmark.sh intensive`

## Integração com Setup

O script `setup_completo.sh` foi atualizado para usar:
```bash
./benchmark.sh quick
```

## Verificação de Containers

O script automaticamente:
- ✅ Verifica se containers pg15, pg17, pg18 estão rodando
- ✅ Testa conectividade com PostgreSQL
- ✅ Configura datasets apropriados para cada modo
- ✅ Gera relatórios HTML automaticamente

## Configurações Testadas

### PostgreSQL 18 (I/O Assíncrono)
- `io_method = worker`
- `io_workers = 8`
- `io_max_concurrency = 128`

### PostgreSQL 15 & 17
- Configurações padrão para comparação

## Troubleshooting

### Containers não estão rodando
```bash
docker-compose up -d
```

### Erro de conectividade
```bash
# Aguardar containers iniciarem
sleep 15
# Verificar status
docker ps -f name=pg
```

### Falta comando 'bc' (modo intensivo)
```bash
brew install bc
```

---

🎯 **Resultado**: Um único arquivo flexível substitui múltiplos scripts, mantendo toda a funcionalidade com interface mais limpa!