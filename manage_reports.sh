#!/bin/bash

# Script para gerenciar relatórios de benchmark

REPORTS_DIR="reports"

echo "📋 GERENCIADOR DE RELATÓRIOS DE BENCHMARK"
echo "========================================"

# Função para listar relatórios
list_reports() {
    echo "📄 Relatórios disponíveis em ./${REPORTS_DIR}:"
    echo ""
    
    if [ -d "$REPORTS_DIR" ] && [ "$(ls -A $REPORTS_DIR 2>/dev/null)" ]; then
        echo "📊 Relatórios HTML:"
        ls -la $REPORTS_DIR/*.html 2>/dev/null | while read -r line; do
            echo "   $line"
        done
        
        echo ""
        echo "📈 Gráficos PNG:"
        ls -la $REPORTS_DIR/*.png 2>/dev/null | while read -r line; do
            echo "   $line"
        done
        
        echo ""
        echo "📝 Arquivos de texto:"
        ls -la $REPORTS_DIR/*.txt 2>/dev/null | while read -r line; do
            echo "   $line"
        done
        
        echo ""
        echo "💾 Espaço total usado:"
        du -sh $REPORTS_DIR
    else
        echo "   (Nenhum relatório encontrado)"
    fi
}

# Função para abrir relatório mais recente
open_latest() {
    LATEST_HTML=$(ls -t $REPORTS_DIR/*.html 2>/dev/null | head -1)
    
    if [ -n "$LATEST_HTML" ]; then
        echo "🚀 Abrindo relatório mais recente: $(basename $LATEST_HTML)"
        if command -v open &> /dev/null; then
            open "$LATEST_HTML"
        else
            echo "   Arquivo: $LATEST_HTML"
        fi
    else
        echo "❌ Nenhum relatório HTML encontrado"
    fi
}

# Função para limpar relatórios antigos
clean_old_reports() {
    if [ -d "$REPORTS_DIR" ]; then
        echo "🧹 Removendo relatórios com mais de 7 dias..."
        find $REPORTS_DIR -name "*.html" -mtime +7 -delete 2>/dev/null
        find $REPORTS_DIR -name "*.txt" -mtime +7 -delete 2>/dev/null
        find $REPORTS_DIR -name "*.png" -mtime +7 -delete 2>/dev/null
        echo "✅ Limpeza concluída"
    fi
}

# Função para criar arquivo README
create_readme() {
    cat > $REPORTS_DIR/README.md << EOF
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

- \`benchmark_com_resultados.sh\` - Benchmark completo com relatório HTML
- \`benchmark_rapido.sh\` - Teste rápido (3-4 min)
- \`benchmark_async_io.sh\` - Foco em I/O assíncrono  
- \`benchmark_io_intensivo.sh\` - Teste extremo de I/O

## 🔧 Gerenciamento

Use o script \`manage_reports.sh\` para:
- Listar relatórios
- Abrir mais recente
- Limpar arquivos antigos

## 📅 Nomenclatura

Arquivos seguem o padrão: \`tipo_benchmark_YYYYMMDD_HHMMSS.extensao\`

Exemplo: \`benchmark_report_20251019_143022.html\`
EOF

    echo "✅ README criado em $REPORTS_DIR/README.md"
}

# Menu principal
case "${1:-menu}" in
    "list"|"ls")
        list_reports
        ;;
    "open"|"view")
        open_latest
        ;;
    "clean")
        clean_old_reports
        ;;
    "readme")
        create_readme
        ;;
    "menu"|*)
        echo "🎯 Opções disponíveis:"
        echo ""
        echo "   ./manage_reports.sh list     # Listar todos os relatórios"
        echo "   ./manage_reports.sh open     # Abrir relatório mais recente"
        echo "   ./manage_reports.sh clean    # Limpar relatórios antigos (>7 dias)"
        echo "   ./manage_reports.sh readme   # Criar arquivo README"
        echo ""
        list_reports
        ;;
esac