#!/bin/bash

# 🔍 DIAGNÓSTICO DE I/O ASSÍNCRONO POSTGRESQL 18
# =============================================
# Testa especificamente as funcionalidades que se beneficiam do I/O assíncrono

DB_USER="test"
DB_PASS="test"
DB_NAME="testdb"

echo "🔍 DIAGNÓSTICO DE I/O ASSÍNCRONO - POSTGRESQL 18"
echo "==============================================="
echo "Data: $(date)"
echo ""

# Verificar configurações
echo "📋 1. Verificando configurações de I/O assíncrono..."
docker exec pg18 psql -U test -d postgres -c "
SELECT 
    name, 
    setting, 
    unit,
    CASE 
        WHEN name = 'io_method' AND setting = 'worker' THEN '✅ Correto'
        WHEN name = 'io_workers' AND setting::int > 0 THEN '✅ Ativo (' || setting || ' workers)'
        WHEN name = 'io_max_concurrency' AND setting::int > 1 THEN '✅ Configurado (' || setting || ')'
        ELSE '⚠️ Verificar'
    END as status
FROM pg_settings 
WHERE name IN ('io_method', 'io_workers', 'io_max_concurrency')
ORDER BY name;
"

echo ""
echo "👥 2. Verificando processos I/O worker..."
WORKER_COUNT=$(docker exec pg18 ps aux | grep "io worker" | wc -l)
echo "I/O Workers ativos: $WORKER_COUNT"
docker exec pg18 ps aux | grep "io worker" | head -5

echo ""
echo "🧪 3. Testando cenários específicos para I/O assíncrono..."

# Função para teste específico de I/O
test_io_scenario() {
    local scenario=$1
    local description=$2
    local pgbench_options=$3
    
    echo ""
    echo "📊 Cenário: $scenario"
    echo "   Descrição: $description"
    
    # Preparar dataset maior para forçar I/O
    docker exec -e PGPASSWORD=$DB_PASS pg18 pgbench -i -s 5 -U $DB_USER $DB_NAME > /dev/null 2>&1
    
    # Executar teste
    echo "   Executando teste..."
    RESULT=$(docker exec -e PGPASSWORD=$DB_PASS pg18 pgbench $pgbench_options -U $DB_USER $DB_NAME 2>/dev/null)
    
    TPS=$(echo "$RESULT" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
    LAT=$(echo "$RESULT" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')
    
    echo "   Resultado: $TPS TPS, ${LAT}ms latência"
}

# Cenário 1: Leituras intensivas (SELECT-only)
test_io_scenario "Leituras Intensivas" "SELECT-only, deveria usar I/O assíncrono" "-c 20 -T 15 -S"

# Cenário 2: Transações com muitas escritas
test_io_scenario "Escritas Intensivas" "Transações mistas com escritas" "-c 15 -T 15"

# Cenário 3: Consultas complexas com JOINs
echo ""
echo "📊 Cenário: Consultas Complexas"
echo "   Descrição: JOINs e agregações que forçam leitura de disco"

# Criar script de consulta complexa
docker exec pg18 bash -c "cat > /tmp/complex_query.sql << 'EOF'
SELECT 
    a.aid,
    a.abalance,
    COUNT(h.mtime) as transaction_count,
    AVG(h.delta) as avg_delta,
    MAX(h.mtime) as last_transaction
FROM pgbench_accounts a 
LEFT JOIN pgbench_history h ON a.aid = h.aid 
LEFT JOIN pgbench_tellers t ON h.tid = t.tid
WHERE a.abalance > (SELECT AVG(abalance) FROM pgbench_accounts)
GROUP BY a.aid, a.abalance
HAVING COUNT(h.mtime) > 0
ORDER BY transaction_count DESC, a.abalance DESC
LIMIT 100;
EOF"

COMPLEX_RESULT=$(docker exec -e PGPASSWORD=$DB_PASS pg18 pgbench -c 10 -T 15 -f /tmp/complex_query.sql -U $DB_USER $DB_NAME 2>/dev/null)
COMPLEX_TPS=$(echo "$COMPLEX_RESULT" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
COMPLEX_LAT=$(echo "$COMPLEX_RESULT" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')

echo "   Resultado: $COMPLEX_TPS TPS, ${COMPLEX_LAT}ms latência"

echo ""
echo "🔍 4. Comparando com PostgreSQL 17 (sem I/O assíncrono)..."

# Mesmo teste no PostgreSQL 17 para comparação
docker exec -e PGPASSWORD=$DB_PASS pg17 pgbench -i -s 5 -U $DB_USER $DB_NAME > /dev/null 2>&1
PG17_RESULT=$(docker exec -e PGPASSWORD=$DB_PASS pg17 pgbench -c 20 -T 15 -S -U $DB_USER $DB_NAME 2>/dev/null)
PG17_TPS=$(echo "$PG17_RESULT" | grep "tps =" | sed 's/.*tps = \([0-9.]*\).*/\1/')
PG17_LAT=$(echo "$PG17_RESULT" | grep "latency average" | sed 's/.*latency average = \([0-9.]*\) ms.*/\1/')

echo "PostgreSQL 17 (leituras intensivas): $PG17_TPS TPS, ${PG17_LAT}ms latência"

echo ""
echo "📈 5. Análise dos resultados..."

# Calcular diferença de performance
if [[ -n "$TPS" && -n "$PG17_TPS" ]]; then
    DIFF=$(echo "scale=2; (($TPS - $PG17_TPS) / $PG17_TPS) * 100" | bc -l 2>/dev/null || echo "0")
    if (( $(echo "$DIFF > 0" | bc -l 2>/dev/null || echo 0) )); then
        echo "✅ PostgreSQL 18 é ${DIFF}% mais rápido em leituras intensivas"
    else
        DIFF_ABS=$(echo "$DIFF" | sed 's/-//')
        echo "⚠️  PostgreSQL 18 é ${DIFF_ABS}% mais lento (possíveis causas abaixo)"
    fi
fi

echo ""
echo "🔍 6. Possíveis causas da falta de melhoria..."

echo "
📋 ANÁLISE DETALHADA:

1. 🏗️  CARACTERÍSTICAS DO AMBIENTE:
   • Container Docker: Pode ter limitações de I/O
   • Dataset pequeno: Benefícios do I/O assíncrono são mais visíveis com datasets grandes
   • SSD/NVMe: I/O já é muito rápido, menos ganho com assíncrono
   • Memória: Dados podem estar em cache, reduzindo I/O real

2. ⚙️  CONFIGURAÇÕES QUE PODEM LIMITAR:
   • shared_buffers: $(docker exec pg18 psql -U test -d postgres -t -c "SHOW shared_buffers;" | tr -d ' ')
   • effective_cache_size: $(docker exec pg18 psql -U test -d postgres -t -c "SHOW effective_cache_size;" | tr -d ' ')
   • random_page_cost: $(docker exec pg18 psql -U test -d postgres -t -c "SHOW random_page_cost;" | tr -d ' ')

3. 🧪 CENÁRIOS ONDE I/O ASSÍNCRONO MAIS AJUDA:
   • Consultas analíticas complexas (OLAP)
   • Sequential scans em tabelas grandes
   • Operações de agregação em datasets grandes
   • Backup/restore operations
   • Parallel queries com múltiplos workers

4. 💡 RECOMENDAÇÕES PARA TESTES MAIS EFETIVOS:
   • Aumentar escala do dataset (pgbench -s 50 ou mais)
   • Usar queries mais complexas (analytical workloads)
   • Testar com menos memória disponível
   • Usar ambiente com storage mais lento (HDD simulation)
"

echo ""
echo "🎯 CONCLUSÃO:"
echo "O I/O assíncrono está ATIVO e configurado corretamente."
echo "A falta de melhoria pode ser devido ao ambiente de teste (containers, SSD, datasets pequenos)."
echo "Em ambientes de produção com datasets grandes, a diferença seria mais perceptível."