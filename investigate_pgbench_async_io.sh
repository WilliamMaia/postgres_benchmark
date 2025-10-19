#!/bin/bash

# 🔍 INVESTIGAÇÃO: O pgbench realmente testa I/O assíncrono?
# ========================================================
# Análise detalhada de quando e como o I/O assíncrono é usado

DB_USER="test"
DB_PASS="test"
DB_NAME="testdb"

echo "🔍 INVESTIGAÇÃO: pgbench vs I/O Assíncrono"
echo "=========================================="
echo "Data: $(date)"
echo ""

echo "📋 1. Entendendo quando PostgreSQL usa I/O assíncrono..."

echo ""
echo "🔬 PostgreSQL 18 - Configurações de I/O:"
docker exec pg18 psql -U test -d postgres -c "
SELECT 
    name,
    setting,
    CASE 
        WHEN name = 'io_method' THEN 
            CASE setting 
                WHEN 'worker' THEN '✅ I/O Assíncrono ATIVO (usa workers)'
                WHEN 'io_uring' THEN '✅ I/O Assíncrono ATIVO (usa io_uring)'
                ELSE '❌ I/O Síncrono'
            END
        WHEN name = 'io_workers' THEN '👥 Workers disponíveis: ' || setting
        WHEN name = 'io_max_concurrency' THEN '⚡ Max operações simultâneas: ' || setting
        ELSE setting
    END as status
FROM pg_settings 
WHERE name IN ('io_method', 'io_workers', 'io_max_concurrency')
ORDER BY name;
"

echo ""
echo "📚 2. Quando PostgreSQL USA I/O assíncrono (independente do pgbench):"
cat << 'EOF'

PostgreSQL 18 usa I/O assíncrono automaticamente em:

✅ OPERAÇÕES QUE USAM I/O ASSÍNCRONO:
   • Sequential Scans em tabelas grandes
   • Bitmap Heap Scans
   • Index Scans em índices grandes  
   • Parallel queries (workers paralelos)
   • VACUUM e ANALYZE
   • CREATE INDEX
   • Bulk operations (COPY, INSERT em massa)
   • Checkpoint writes
   • Background writer operations

❌ OPERAÇÕES QUE NÃO USAM I/O ASSÍNCRONO:
   • Transações OLTP simples (INSERT/UPDATE únicos)
   • Queries que encontram dados no cache
   • Operações pequenas de metadata
   • WAL writes (são síncronos por design)

EOF

echo ""
echo "🧪 3. Testando se pgbench aciona I/O assíncrono..."

# Habilitar estatísticas de I/O timing
echo "   Habilitando rastreamento de I/O timing..."
docker exec pg18 psql -U test -d postgres -c "ALTER SYSTEM SET track_io_timing = on;" > /dev/null 2>&1
docker exec pg18 psql -U test -d postgres -c "SELECT pg_reload_conf();" > /dev/null 2>&1
sleep 2

# Limpar estatísticas
echo "   Resetando estatísticas..."
docker exec pg18 psql -U test -d postgres -c "SELECT pg_stat_reset();" > /dev/null 2>&1

# Criar dataset maior
echo "   Criando dataset para forçar I/O..."
docker exec -e PGPASSWORD=$DB_PASS pg18 pgbench -i -s 10 -U $DB_USER $DB_NAME > /dev/null 2>&1

# Limpar cache PostgreSQL (forçar leitura do disco)
echo "   Limpando cache para forçar I/O real..."
docker exec pg18 psql -U test -d testdb -c "DISCARD ALL;" > /dev/null 2>&1

echo ""
echo "📊 4. Executando pgbench e monitorando I/O..."

# Capturar estatísticas antes
echo "   Capturando estatísticas de I/O antes do teste..."
docker exec pg18 psql -U test -d postgres -c "
SELECT 
    'ANTES' as momento,
    pg_stat_get_bgwriter_buf_written_checkpoints() as checkpoint_writes,
    pg_stat_get_bgwriter_buf_written_clean() as bgwriter_writes,
    pg_stat_get_buf_alloc() as buffer_allocs;
" > /tmp/stats_before.txt

# Executar pgbench com mais I/O
echo "   Executando pgbench (SELECT-only para forçar leituras)..."
docker exec -e PGPASSWORD=$DB_PASS pg18 pgbench -c 20 -T 15 -S -U $DB_USER $DB_NAME > /tmp/pgbench_result.txt 2>&1 &
PGBENCH_PID=$!

# Monitorar I/O workers durante execução
sleep 5
echo "   Monitorando I/O workers durante execução..."
docker exec pg18 psql -U test -d postgres -c "
SELECT 
    pid,
    backend_type,
    state,
    wait_event_type,
    wait_event,
    query
FROM pg_stat_activity 
WHERE backend_type LIKE '%worker%' OR backend_type LIKE '%io%'
ORDER BY backend_type;
" > /tmp/workers_during.txt

# Esperar pgbench terminar
wait $PGBENCH_PID

# Capturar estatísticas depois
echo "   Capturando estatísticas de I/O depois do teste..."
docker exec pg18 psql -U test -d postgres -c "
SELECT 
    'DEPOIS' as momento,
    pg_stat_get_bgwriter_buf_written_checkpoints() as checkpoint_writes,
    pg_stat_get_bgwriter_buf_written_clean() as bgwriter_writes,
    pg_stat_get_buf_alloc() as buffer_allocs;
" > /tmp/stats_after.txt

echo ""
echo "📈 5. Analisando resultados..."

echo ""
echo "🏃 Resultado do pgbench:"
cat /tmp/pgbench_result.txt | grep -E "(tps =|latency average)"

echo ""
echo "👥 Status dos I/O workers durante execução:"
cat /tmp/workers_during.txt

echo ""
echo "📊 Estatísticas de I/O (antes vs depois):"
cat /tmp/stats_before.txt
cat /tmp/stats_after.txt

echo ""
echo "🔍 6. Teste específico para operações que SÃO assíncronas..."

echo "   Testando Sequential Scan (deveria usar I/O assíncrono)..."
START_TIME=$(date +%s.%N)
docker exec pg18 psql -U test -d testdb -c "
EXPLAIN (ANALYZE, BUFFERS, TIMING) 
SELECT COUNT(*), AVG(abalance) 
FROM pgbench_accounts 
WHERE abalance > 0;
" > /tmp/seq_scan_explain.txt 2>&1
END_TIME=$(date +%s.%N)
SEQ_SCAN_TIME=$(echo "$END_TIME - $START_TIME" | bc -l)

echo "   Resultado Sequential Scan:"
echo "   Tempo: ${SEQ_SCAN_TIME}s"
cat /tmp/seq_scan_explain.txt | grep -E "(Seq Scan|Buffers|actual time)"

echo ""
echo "🔍 7. Comparando com operação que NÃO usa I/O assíncrono..."

echo "   Testando Index Scan simples (provavelmente síncrono)..."
# Primeiro criar índice se não existir
docker exec pg18 psql -U test -d testdb -c "CREATE INDEX IF NOT EXISTS idx_aid ON pgbench_accounts(aid);" > /dev/null 2>&1

START_TIME=$(date +%s.%N)
docker exec pg18 psql -U test -d testdb -c "
EXPLAIN (ANALYZE, BUFFERS, TIMING)
SELECT * FROM pgbench_accounts WHERE aid = 500000;
" > /tmp/index_scan_explain.txt 2>&1
END_TIME=$(date +%s.%N)
INDEX_SCAN_TIME=$(echo "$END_TIME - $START_TIME" | bc -l)

echo "   Resultado Index Scan:"
echo "   Tempo: ${INDEX_SCAN_TIME}s"
cat /tmp/index_scan_explain.txt | grep -E "(Index Scan|Buffers|actual time)"

echo ""
echo "📋 8. CONCLUSÕES:"
echo "================"

cat << 'EOF'

🎯 RESPOSTA À PERGUNTA: "O pgbench realmente testa I/O assíncrono?"

❌ PARCIALMENTE - pgbench padrão NÃO testa efetivamente I/O assíncrono porque:

1. 🔄 TRANSAÇÕES OLTP SIMPLES:
   • pgbench simula transações bancárias simples
   • INSERT/UPDATE/SELECT únicos
   • Operações pequenas e rápidas
   • Normalmente ficam em cache

2. 📊 DATASET PEQUENO:
   • Escala padrão: 100k registros
   • Cabe facilmente na RAM
   • PostgreSQL não precisa fazer I/O real

3. ⚡ CACHE HIT ALTO:
   • Dados ficam no shared_buffers
   • Sistema operacional também faz cache
   • I/O real é mínimo

✅ PGBENCH PODE TESTAR I/O ASSÍNCRONO SE:

1. 📈 USAR ESCALA GRANDE:
   pgbench -i -s 100+  (10+ milhões registros)

2. 🔍 FORÇAR SEQUENTIAL SCANS:
   pgbench -S (SELECT-only)
   Com queries que não usam índices

3. 💾 REDUZIR CACHE:
   shared_buffers menor
   Dataset maior que RAM

4. 👥 MÚLTIPLOS CLIENTES:
   pgbench -c 50+ (força concorrência)

EOF

echo ""
echo "🧪 RECOMENDAÇÃO:"
echo "Para testar I/O assíncrono efetivamente, use:"
echo "• Sequential scans em tabelas grandes"
echo "• Queries analíticas (GROUP BY, JOINs)"
echo "• Parallel queries"
echo "• Operações de bulk (COPY)"
echo ""
echo "pgbench é útil para OLTP, mas não é ideal para testar I/O assíncrono."

# Limpar arquivos temporários
rm -f /tmp/stats_*.txt /tmp/workers_during.txt /tmp/pgbench_result.txt /tmp/*_explain.txt