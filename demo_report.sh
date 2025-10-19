#!/bin/bash

# Script de demonstração - usa dados simulados para mostrar o relatório
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
REPORTS_DIR="reports"
HTML_REPORT="${REPORTS_DIR}/demo_benchmark_report_${TIMESTAMP}.html"

# Criar pasta de relatórios se não existir
mkdir -p $REPORTS_DIR

# Arrays com dados de exemplo
VERSIONS=("PostgreSQL 15" "PostgreSQL 17" "PostgreSQL 18")
TPS_VALUES=(5096.145485 5033.068622 5122.994811)
LATENCY_VALUES=(1.962 1.987 1.952)

# Função para criar relatório HTML (mesma do script principal)
create_html_report() {
    cat > $HTML_REPORT << EOF
<!DOCTYPE html>
<html lang="pt-BR">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Relatório de Benchmark PostgreSQL</title>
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
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>🚀 Relatório de Benchmark PostgreSQL</h1>
            <p>Comparação de Performance entre Versões</p>
            <p><strong>Data:</strong> $(date +"%d/%m/%Y às %H:%M:%S")</p>
        </div>

        <div class="metadata">
            <h3>📋 Configurações do Teste</h3>
            <ul>
                <li><strong>Clientes simultâneos:</strong> 10</li>
                <li><strong>Duração:</strong> 30 segundos</li>
                <li><strong>Tipo de transação:</strong> TPC-B (pgbench)</li>
                <li><strong>Banco de dados:</strong> testdb</li>
                <li><strong>Usuário:</strong> test</li>
            </ul>
        </div>

        <h2>📊 Gráfico de TPS (Transações Por Segundo)</h2>
        <div class="chart-container">
            <canvas id="tpsChart"></canvas>
        </div>

        <h2>⏱️ Gráfico de Latência Média (ms)</h2>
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
            <p>Este benchmark foi executado em containers Docker usando pgbench com configurações padrão.</p>
            <p>Os resultados podem variar dependendo da configuração do sistema e carga de trabalho.</p>
        </div>
    </div>

    <script>
        // Dados do benchmark
        const versions = [$(printf '"%s",' "${VERSIONS[@]}" | sed 's/,$//')]
        const tpsData = [$(printf '%s,' "${TPS_VALUES[@]}" | sed 's/,$//')]
        const latencyData = [$(printf '%s,' "${LATENCY_VALUES[@]}" | sed 's/,$//')]

        // Configuração do gráfico TPS
        const tpsCtx = document.getElementById('tpsChart').getContext('2d');
        new Chart(tpsCtx, {
            type: 'bar',
            data: {
                labels: versions,
                datasets: [{
                    label: 'TPS (Transações Por Segundo)',
                    data: tpsData,
                    backgroundColor: ['#3498db', '#e74c3c', '#2ecc71'],
                    borderColor: ['#2980b9', '#c0392b', '#27ae60'],
                    borderWidth: 2
                }]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                scales: {
                    y: {
                        beginAtZero: true,
                        title: {
                            display: true,
                            text: 'Transações Por Segundo'
                        }
                    }
                },
                plugins: {
                    legend: {
                        display: false
                    },
                    title: {
                        display: true,
                        text: 'Performance TPS por Versão'
                    }
                }
            }
        });

        // Configuração do gráfico Latência
        const latencyCtx = document.getElementById('latencyChart').getContext('2d');
        new Chart(latencyCtx, {
            type: 'line',
            data: {
                labels: versions,
                datasets: [{
                    label: 'Latência Média (ms)',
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
                scales: {
                    y: {
                        beginAtZero: true,
                        title: {
                            display: true,
                            text: 'Latência (milissegundos)'
                        }
                    }
                },
                plugins: {
                    legend: {
                        display: false
                    },
                    title: {
                        display: true,
                        text: 'Latência Média por Versão'
                    }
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
                <td class="\${tpsData[i] === maxTps ? 'best-performance' : ''}">\${tpsData[i].toFixed(2)}</td>
                <td class="\${latencyData[i] === minLatency ? 'best-performance' : ''}">\${latencyData[i]}</td>
                <td>\${performance}%</td>
            \`;
        }
    </script>
</body>
</html>
EOF
}

echo "🎯 Gerando relatório de demonstração..."
create_html_report
echo "✅ Relatório HTML criado: $HTML_REPORT"

# Abrir no navegador se possível
if command -v open &> /dev/null; then
    echo "🚀 Abrindo relatório no navegador..."
    open $HTML_REPORT
fi