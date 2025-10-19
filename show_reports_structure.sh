#!/bin/bash

# Script para demonstrar a organização dos relatórios

echo "📁 ESTRUTURA DE RELATÓRIOS ORGANIZADA"
echo "===================================="
echo ""

echo "🎯 A pasta 'reports' foi criada para organizar todos os relatórios:"
echo ""

tree reports/ 2>/dev/null || ls -la reports/

echo ""
echo "🔧 Scripts modificados para usar a pasta 'reports':"
echo "   ✅ benchmark_com_resultados.sh"  
echo "   ✅ benchmark_io_intensivo.sh"
echo "   ✅ demo_report.sh"
echo ""

echo "📋 Comandos úteis para gerenciar relatórios:"
echo ""
echo "   ./manage_reports.sh list     # Ver todos os relatórios"
echo "   ./manage_reports.sh open     # Abrir o mais recente"
echo "   ./manage_reports.sh clean    # Limpar arquivos antigos"
echo ""

echo "🚀 Exemplo de uso:"
echo "   1. Execute um benchmark:"
echo "      ./benchmark_rapido.sh"
echo ""
echo "   2. Veja os relatórios gerados:"
echo "      ./manage_reports.sh list"
echo ""
echo "   3. Abra o relatório mais recente:"
echo "      ./manage_reports.sh open"
echo ""

echo "💡 Vantagens da organização:"
echo "   • Todos os relatórios em um local"
echo "   • Fácil backup da pasta 'reports'"
echo "   • Gerenciamento automático de arquivos antigos"
echo "   • README explicativo incluído"