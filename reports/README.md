# 📊 Relatórios de Benchmark PostgreSQL

Esta pasta contém os relatórios gerados pelos scripts de benchmark.

## 📁 Tipos de Arquivo

### 📊 Relatórios HTML (.html)
- Relatórios interativos com gráficos
- Abra no navegador para visualizar
- Contém gráficos de TPS e latência

### 📈 Gráficos PNG (.png)
- Versão estática dos gráficos
- Útil para documentação
- Gerado automaticamente (se Python disponível)

### 📝 Logs de Texto (.txt)
- Resultados detalhados dos testes
- Contém saída completa do pgbench
- Útil para análise técnica

## 🚀 Scripts Disponíveis

- `benchmark_com_resultados.sh` - Benchmark completo com relatório HTML
- `benchmark_rapido.sh` - Teste rápido (3-4 min)
- `benchmark_async_io.sh` - Foco em I/O assíncrono  
- `benchmark_io_intensivo.sh` - Teste extremo de I/O

## 🔧 Gerenciamento

Use o script `manage_reports.sh` para:
- Listar relatórios
- Abrir mais recente
- Limpar arquivos antigos

## 📅 Nomenclatura

Arquivos seguem o padrão: `tipo_benchmark_YYYYMMDD_HHMMSS.extensao`

Exemplo: `benchmark_report_20251019_143022.html`
