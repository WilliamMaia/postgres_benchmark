#!/bin/bash

# 🚀 BENCHMARK POSTGRESQL UNIFICADO
# ================================
# Script único para todos os tipos de benchmark
# Uso: ./benchmark_unified.sh [modo] [duração]
#
# Modos disponíveis:
#   quick    - Teste rápido (padrão: 10s por versão)
#   standard - Teste padrão (padrão: 30s por versão)
#   intensive - Teste intensivo (padrão: 60s por versão)
#   custom   - Personalizável
#
# Exemplos:
#   ./benchmark_unified.sh quick
#   ./benchmark_unified.sh standard 20
#   ./benchmark_unified.sh intensive 120

# Configurações padrão
DB_USER="test"
DB_PASS="test"
DB_NAME="testdb"

# Parâmetros de entrada
MODE=${1:-quick}
CUSTOM_DURATION=${2:-""}

# Configurações por modo
case $MODE in
    "quick")
        CLIENTS=5
        DURATION=10
        SCALE=1
        DESCRIPTION="Teste Rápido (5 clientes, ${CUSTOM_DURATION:-10}s)"
        ;;
    "standard")
        CLIENTS=10
        DURATION=30
        SCALE=2
        DESCRIPTION="Teste Padrão (10 clientes, ${CUSTOM_DURATION:-30}s)"
        ;;
    "intensive")
        CLIENTS=20
        DURATION=60
        SCALE=5
        DESCRIPTION="Teste Intensivo (20 clientes, ${CUSTOM_DURATION:-60}s)"
        ;;
    "custom")
        echo "🔧 Modo Personalizado - Configure os parâmetros:"
        read -p "Número de clientes (padrão: 10): " CLIENTS
        read -p "Duração em segundos (padrão: 30): " DURATION
        read -p "Escala do dataset (1-10, padrão: 2): " SCALE
        CLIENTS=${CLIENTS:-10}
        DURATION=${DURATION:-30}
        SCALE=${SCALE:-2}
        DESCRIPTION="Teste Personalizado ($CLIENTS clientes, ${DURATION}s)"
        ;;
    *)
        echo "❌ Modo inválido: $MODE"
        echo "Modos disponíveis: quick, standard, intensive, custom"
        exit 1
        ;;
esac

# Aplicar duração customizada se fornecida
if [[ -n "$CUSTOM_DURATION" ]]; then
    DURATION=$CUSTOM_DURATION
fi

# Configuração de arquivos
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
REPORTS_DIR="reports"
RESULTS_FILE="${REPORTS_DIR}/${MODE}_benchmark_${TIMESTAMP}.txt"
HTML_REPORT="${REPORTS_DIR}/${MODE}_benchmark_report_${TIMESTAMP}.html"

# Criar pasta de relatórios
mkdir -p $REPORTS_DIR

# Arrays para dados dos gráficos
declare -a VERSIONS=()
declare -a TPS_VALUES=()
declare -a LATENCY_VALUES=()

# Função para exibir cabeçalho
show_header() {
    local total_time=$((DURATION * 3 + 30))
    cat << EOF | tee $RESULTS_FILE
🚀 BENCHMARK POSTGRESQL - $(echo $MODE | tr '[:lower:]' '[:upper:]')
================================
📋 Configuração:
   • Modo: $DESCRIPTION
   • Escala do dataset: $SCALE ($(($SCALE * 100))k registros)
   • Duração por versão: ${DURATION}s
   • Tempo total estimado: ${total_time}s

📅 Data: $(date)
🎯 Testando PostgreSQL 15, 17 e 18 (I/O Assíncrono)

EOF
}

# Função para verificar dependências
check_dependencies() {
    echo "🔍 Verificando dependências..." | tee -a $RESULTS_FILE
    
    # Verificar containers
    for container in pg15 pg17 pg18; do
        if ! docker ps | grep -q $container; then
            echo "❌ Container $container não está rodando" | tee -a $RESULTS_FILE
            echo "💡 Execute: docker-compose up -d" | tee -a $RESULTS_FILE
            exit 1
        fi
    done
    
    # Verificar conectividade
    for container in pg15 pg17 pg18; do
        if ! docker exec $container pg_isready -U $DB_USER >/dev/null 2>&1; then
            echo "❌ Container $container não está aceitando conexões" | tee -a $RESULTS_FILE
            exit 1
        fi
    done
    
    echo "✅ Todos os containers estão prontos" | tee -a $RESULTS_FILE
    echo "" | tee -a $RESULTS_FILE
}

# Função principal de teste
run_benchmark_test() {
    local port=$1
    local label=$2
    local container_name=$3
    
    echo "🚀 Testando $label..." | tee -a $RESULTS_FILE
    
    # Preparar dataset
    echo "  📋 Preparando dataset (escala $SCALE)..." | tee -a $RESULTS_FILE
    docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -i -s $SCALE -U $DB_USER $DB_NAME > /dev/null
    
    # Executar benchmark baseado no modo
    case $MODE in
        "quick")
            # Teste simples e rápido
            echo "  ⚡ Executando teste rápido ($CLIENTS clientes, ${DURATION}s)..." | tee -a $RESULTS_FILE
            RESULT=$(docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -c $CLIENTS -T $DURATION -U $DB_USER $DB_NAME)
            ;;
        "standard")
            # Teste padrão com transações mistas
            echo "  📊 Executando teste padrão ($CLIENTS clientes, ${DURATION}s)..." | tee -a $RESULTS_FILE
            RESULT=$(docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -c $CLIENTS -T $DURATION -U $DB_USER $DB_NAME)
            ;;
        "intensive")
            # Teste intensivo com múltiplos cenários
            echo "  🔥 Executando teste intensivo..." | tee -a $RESULTS_FILE
            
            # Teste 1: Leitura intensiva
            echo "    • Leitura intensiva (${DURATION}s)..." | tee -a $RESULTS_FILE
            RESULT1=$(docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -c $CLIENTS -T $DURATION -S -U $DB_USER $DB_NAME)
            
            # Teste 2: Transações mistas
            echo "    • Transações mistas (${DURATION}s)..." | tee -a $RESULTS_FILE
            RESULT2=$(docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -c $CLIENTS -T $DURATION -U $DB_USER $DB_NAME)
            
            # Calcular média ponderada
            TPS1=$(echo "$RESULT1" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
            TPS2=$(echo "$RESULT2" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
            LAT1=$(echo "$RESULT1" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')
            LAT2=$(echo "$RESULT2" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')
            
            # Simular resultado combinado
            COMBINED_TPS=$(echo "scale=2; ($TPS1 * 0.6) + ($TPS2 * 0.4)" | bc -l 2>/dev/null || echo "$TPS2")
            COMBINED_LAT=$(echo "scale=3; ($LAT1 * 0.6) + ($LAT2 * 0.4)" | bc -l 2>/dev/null || echo "$LAT2")
            
            RESULT="tps = ${COMBINED_TPS} (excluding connections establishing)
latency average = ${COMBINED_LAT} ms"
            ;;
        "custom")
            # Teste personalizado
            echo "  🔧 Executando teste personalizado ($CLIENTS clientes, ${DURATION}s)..." | tee -a $RESULTS_FILE
            RESULT=$(docker exec -e PGPASSWORD=$DB_PASS $container_name pgbench -c $CLIENTS -T $DURATION -U $DB_USER $DB_NAME)
            ;;
    esac
    
    # Extrair métricas
    TPS=$(echo "$RESULT" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
    LAT=$(echo "$RESULT" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')
    
    # Validar dados extraídos
    if [[ -z "$TPS" ]] || [[ -z "$LAT" ]]; then
        echo "  ⚠️  Erro ao extrair métricas do benchmark" | tee -a $RESULTS_FILE
        TPS="0"
        LAT="999"
    fi
    
    # Armazenar dados
    VERSIONS+=("$label")
    TPS_VALUES+=("$TPS")
    LATENCY_VALUES+=("$LAT")
    
    echo "  ✅ Resultado: $TPS TPS, ${LAT}ms latência" | tee -a $RESULTS_FILE
    echo "" | tee -a $RESULTS_FILE
}

# Função para criar relatório HTML
create_html_report() {
    cat > $HTML_REPORT << EOF
<!DOCTYPE html>
<html lang="pt-BR">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Benchmark PostgreSQL - $MODE</title>
    <script src="https://cdn.jsdelivr.net/npm/chart.js"></script>
    <style>
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            margin: 40px;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 1200px;
            margin: 0 auto;
            background: white;
            padding: 30px;
            border-radius: 10px;
            box-shadow: 0 4px 6px rgba(0,0,0,0.1);
        }
        .header {
            text-align: center;
            color: #2c3e50;
            border-bottom: 3px solid #3498db;
            padding-bottom: 20px;
            margin-bottom: 30px;
        }
        .chart-container {
            width: 100%;
            height: 400px;
            margin: 30px 0;
            padding: 20px;
            background: #fafafa;
            border-radius: 8px;
        }
        .summary-table {
            width: 100%;
            border-collapse: collapse;
            margin: 30px 0;
        }
        .summary-table th, .summary-table td {
            border: 1px solid #ddd;
            padding: 12px;
            text-align: center;
        }
        .summary-table th {
            background-color: #3498db;
            color: white;
        }
        .summary-table tr:nth-child(even) {
            background-color: #f2f2f2;
        }
        .best-performance {
            background-color: #2ecc71 !important;
            color: white;
            font-weight: bold;
        }
        .metadata {
            background: #ecf0f1;
            padding: 15px;
            border-radius: 5px;
            margin: 20px 0;
        }
        .mode-badge {
            display: inline-block;
            padding: 5px 15px;
            background: #3498db;
            color: white;
            border-radius: 20px;
            font-weight: bold;
            text-transform: uppercase;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🚀 Benchmark PostgreSQL</h1>
            <span class="mode-badge">$MODE</span>
            <p>$DESCRIPTION</p>
            <p><strong>Data:</strong> $(date +"%d/%m/%Y às %H:%M:%S")</p>
        </div>

        <div class="metadata">
            <h3>📋 Configurações do Teste</h3>
            <ul>
                <li><strong>Modo:</strong> $MODE</li>
                <li><strong>Clientes simultâneos:</strong> $CLIENTS</li>
                <li><strong>Duração por versão:</strong> ${DURATION}s</li>
                <li><strong>Escala do dataset:</strong> $SCALE ($(($SCALE * 100))k registros)</li>
                <li><strong>Banco de dados:</strong> $DB_NAME</li>
            </ul>
        </div>

        <h2>📊 TPS (Transações Por Segundo)</h2>
        <div class="chart-container">
            <canvas id="tpsChart"></canvas>
        </div>

        <h2>⏱️ Latência Média (ms)</h2>
        <div class="chart-container">
            <canvas id="latencyChart"></canvas>
        </div>

        <h2>📈 Resumo Comparativo</h2>
        <table class="summary-table" id="summaryTable">
            <thead>
                <tr>
                    <th>Versão PostgreSQL</th>
                    <th>TPS</th>
                    <th>Latência Média (ms)</th>
                    <th>Performance Relativa</th>
                </tr>
            </thead>
            <tbody id="summaryBody">
            </tbody>
        </table>

        <div class="metadata">
            <h3>💡 Observações</h3>
            <p>Benchmark executado em modo <strong>$MODE</strong> usando pgbench.</p>
            <p>PostgreSQL 18 configurado com I/O assíncrono: io_method=worker, io_workers=8.</p>
        </div>
    </div>

    <script>
        const versions = [$(printf '"%s",' "${VERSIONS[@]}" | sed 's/,$//')]
        const tpsData = [$(printf '%s,' "${TPS_VALUES[@]}" | sed 's/,$//')]
        const latencyData = [$(printf '%s,' "${LATENCY_VALUES[@]}" | sed 's/,$//')]

        // Gráfico TPS
        const tpsCtx = document.getElementById('tpsChart').getContext('2d');
        new Chart(tpsCtx, {
            type: 'bar',
            data: {
                labels: versions,
                datasets: [{
                    label: 'TPS',
                    data: tpsData,
                    backgroundColor: ['#3498db', '#e74c3c', '#2ecc71'],
                    borderColor: ['#2980b9', '#c0392b', '#27ae60'],
                    borderWidth: 2
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: { y: { beginAtZero: true } },
                plugins: {
                    legend: { display: false },
                    title: { display: true, text: 'Performance TPS por Versão' }
                }
            }
        });

        // Gráfico Latência
        const latencyCtx = document.getElementById('latencyChart').getContext('2d');
        new Chart(latencyCtx, {
            type: 'line',
            data: {
                labels: versions,
                datasets: [{
                    label: 'Latência (ms)',
                    data: latencyData,
                    backgroundColor: 'rgba(231, 76, 60, 0.2)',
                    borderColor: '#e74c3c',
                    borderWidth: 3,
                    tension: 0.4,
                    fill: true
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: { y: { beginAtZero: true } },
                plugins: {
                    legend: { display: false },
                    title: { display: true, text: 'Latência Média por Versão' }
                }
            }
        });

        // Preencher tabela resumo
        const summaryBody = document.getElementById('summaryBody');
        const maxTps = Math.max(...tpsData);
        const minLatency = Math.min(...latencyData);

        for (let i = 0; i < versions.length; i++) {
            const row = summaryBody.insertRow();
            const performance = ((tpsData[i] / maxTps) * 100).toFixed(1);
            
            row.innerHTML = \`
                <td>\${versions[i]}</td>
                <td class="\${tpsData[i] == maxTps ? 'best-performance' : ''}">\${parseFloat(tpsData[i]).toFixed(2)}</td>
                <td class="\${latencyData[i] == minLatency ? 'best-performance' : ''}">\${parseFloat(latencyData[i]).toFixed(3)}</td>
                <td>\${performance}%</td>
            \`;
        }
    </script>
</body>
</html>
EOF
}

# Função para mostrar resumo final
show_summary() {
    echo "📊 RESUMO FINAL" | tee -a $RESULTS_FILE
    echo "===============" | tee -a $RESULTS_FILE
    echo "" | tee -a $RESULTS_FILE
    
    for i in "${!VERSIONS[@]}"; do
        echo "🔹 ${VERSIONS[$i]}: ${TPS_VALUES[$i]} TPS, ${LATENCY_VALUES[$i]}ms" | tee -a $RESULTS_FILE
    done
    
    echo "" | tee -a $RESULTS_FILE
    echo "📄 Resultados completos: $RESULTS_FILE" | tee -a $RESULTS_FILE
    echo "🌐 Relatório HTML: $HTML_REPORT" | tee -a $RESULTS_FILE
    echo "" | tee -a $RESULTS_FILE
}

# Função principal
main() {
    show_header
    check_dependencies
    
    # Executar testes nas três versões
    run_benchmark_test 54315 "PostgreSQL 15" "pg15"
    run_benchmark_test 54317 "PostgreSQL 17" "pg17"
    run_benchmark_test 54318 "PostgreSQL 18 (I/O Assíncrono)" "pg18"
    
    echo "📊 Gerando relatório HTML..." | tee -a $RESULTS_FILE
    create_html_report
    
    show_summary
    
    # Tentar abrir relatório automaticamente
    if command -v open &> /dev/null; then
        echo "🚀 Abrindo relatório no navegador..."
        open $HTML_REPORT
    fi
    
    echo "✅ Benchmark $MODE concluído com sucesso!" | tee -a $RESULTS_FILE
}

# Verificar se bc está disponível para cálculos (se necessário)
if [[ "$MODE" == "intensive" ]] && ! command -v bc &> /dev/null; then
    echo "⚠️  Comando 'bc' necessário para modo intensivo"
    echo "💡 Instale com: brew install bc"
    exit 1
fi

# Executar
main