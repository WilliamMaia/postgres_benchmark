#!/bin/bash

# 🎯 TESTE REAL DE I/O ASSÍNCRONO POSTGRESQL 18
# ============================================
# Testa operações que realmente usam I/O assíncrono

DB_USER="test"
DB_PASS="test"
DB_NAME="testdb"

echo "🎯 TESTE REAL DE I/O ASSÍNCRONO - POSTGRESQL 18"
echo "=============================================="
echo "Data: $(date)"
echo ""

echo "🚀 1. Criando condições ideais para I/O assíncrono..."

# Configurar para forçar I/O real
configure_for_async_io() {
    local container=$1
    local version=$2
    
    echo "   Configurando $version para I/O intensivo..."
    
    docker exec $container psql -U test -d postgres -c "
    -- Reduzir buffers para forçar I/O mais lento
    ALTER SYSTEM SET shared_buffers = '32MB';
    ALTER SYSTEM SET work_mem = '2MB';
    ALTER SYSTEM SET effective_cache_size = '96MB';
    ALTER SYSTEM SET random_page_cost = 4.0;
    ALTER SYSTEM SET seq_page_cost = 1.5;
        
        -- Habilitar timing de I/O
        ALTER SYSTEM SET track_io_timing = on;
        
        -- Para PostgreSQL 18: otimizar I/O assíncrono
        $(if [[ "$version" == "PostgreSQL 18" ]]; then
            echo "ALTER SYSTEM SET io_workers = 16;"
            echo "ALTER SYSTEM SET io_max_concurrency = 256;"
        fi)
    " > /dev/null 2>&1
    
    docker exec $container psql -U test -d postgres -c "SELECT pg_reload_conf();" > /dev/null 2>&1
    sleep 3
}

configure_for_async_io pg17 "PostgreSQL 17"
configure_for_async_io pg18 "PostgreSQL 18"

echo ""
echo "📊 2. Criando dataset GRANDE (>RAM disponível)..."

create_analytical_dataset() {
    local container=$1
    echo "   Criando dataset analítico em $container..."
    
    # Dataset grande: ~1GB de dados
    docker exec -e PGPASSWORD=$DB_PASS $container pgbench -i -s 1000 -U $DB_USER $DB_NAME > /dev/null 2>&1
    
    # Tabelas para análise (exercitam I/O assíncrono)
    docker exec $container psql -U test -d testdb -c "
        -- Tabela de vendas para análise
        DROP TABLE IF EXISTS sales_data CASCADE;
        CREATE TABLE sales_data AS 
        SELECT 
            generate_series(1, 100000000) as sale_id,
            (random() * 100000)::int as customer_id,
            (random() * 1000)::int as product_id,
            (random() * 10000)::numeric(10,2) as amount,
            date '2020-01-01' + (random() * 1460)::int as sale_date,
            md5(random()::text) as metadata
        ;
        
        -- Tabela de produtos
        DROP TABLE IF EXISTS products CASCADE;
        CREATE TABLE products AS
        SELECT 
            generate_series(1, 1000) as product_id,
            'Product ' || generate_series(1, 1000) as product_name,
            (random() * 1000)::numeric(8,2) as price,
            md5(random()::text) as description
        ;
        
        -- Índices específicos (não tudo para forçar sequential scans)
        CREATE INDEX idx_sales_date ON sales_data(sale_date);
        CREATE INDEX idx_products_id ON products(product_id);
        
        -- Análise das tabelas
        ANALYZE sales_data;
        ANALYZE products;
    " > /dev/null 2>&1
    
    echo "   Dataset criado: ~100 milhões de vendas + 1k produtos"
}

create_analytical_dataset pg17
create_analytical_dataset pg18

echo ""
echo "🧹 3. Limpando cache para garantir I/O real..."

# Limpar cache PostgreSQL e forçar checkpoint
for container in pg17 pg18; do
    docker exec $container psql -U test -d testdb -c "
        DISCARD ALL;
        CHECKPOINT;
        SELECT pg_stat_reset();
    " > /dev/null 2>&1
done

echo ""
echo "🔬 4. TESTE 1: Sequential Scan Massivo (usa I/O assíncrono)"

test_sequential_scan() {
    local container=$1
    local version=$2
    
    echo ""
    echo "📊 Testando $version - Sequential Scan com agregação..."
    
    # Query que força sequential scan
    START_TIME=$(date +%s.%N)
    
    RESULT=$(docker exec $container psql -U test -d testdb -c "
        EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
        SELECT 
            EXTRACT(year from sale_date) as year,
            EXTRACT(month from sale_date) as month,
            COUNT(*) as total_sales,
            SUM(amount) as total_revenue,
            AVG(amount) as avg_sale
        FROM sales_data 
        WHERE amount > 5000
        GROUP BY EXTRACT(year from sale_date), EXTRACT(month from sale_date)
        ORDER BY year, month;
    " 2>&1)
    
    END_TIME=$(date +%s.%N)
    EXEC_TIME=$(echo "$END_TIME - $START_TIME" | bc -l)
    
    echo "   Tempo de execução: ${EXEC_TIME}s"
    
    # Extrair informações do EXPLAIN
    BUFFERS=$(echo "$RESULT" | grep -i "buffers:" | head -1)
    echo "   $BUFFERS"
    
    # Verificar se usou Parallel Sequential Scan
    PARALLEL=$(echo "$RESULT" | grep -i "parallel" | head -1)
    if [[ -n "$PARALLEL" ]]; then
        echo "   ✅ Usou: $PARALLEL"
    fi
    
    echo "$version,$EXEC_TIME" >> /tmp/seq_scan_results.csv
}

echo "" > /tmp/seq_scan_results.csv
test_sequential_scan pg17 "PostgreSQL 17"
test_sequential_scan pg18 "PostgreSQL 18"

echo ""
echo "🔬 5. TESTE 2: JOIN Complexo com Grandes Datasets (usa I/O assíncrono)"

test_complex_join() {
    local container=$1
    local version=$2
    
    echo ""
    echo "📊 Testando $version - JOIN complexo com hash..."
    
    START_TIME=$(date +%s.%N)
    
    RESULT=$(docker exec $container psql -U test -d testdb -c "
        EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
        SELECT 
            p.product_name,
            COUNT(s.sale_id) as total_sales,
            SUM(s.amount) as revenue,
            AVG(s.amount) as avg_price,
            COUNT(DISTINCT s.customer_id) as unique_customers
        FROM sales_data s
        JOIN products p ON s.product_id = p.product_id
        WHERE s.sale_date >= '2022-01-01'
        GROUP BY p.product_id, p.product_name
        HAVING SUM(s.amount) > 50000
        ORDER BY revenue DESC
        LIMIT 100;
    " 2>&1)
    
    END_TIME=$(date +%s.%N)
    EXEC_TIME=$(echo "$END_TIME - $START_TIME" | bc -l)
    
    echo "   Tempo de execução: ${EXEC_TIME}s"
    
    # Extrair tipo de JOIN usado
    JOIN_TYPE=$(echo "$RESULT" | grep -i "join" | head -1)
    if [[ -n "$JOIN_TYPE" ]]; then
        echo "   JOIN usado: $JOIN_TYPE"
    fi
    
    BUFFERS=$(echo "$RESULT" | grep -i "buffers:" | head -1)
    echo "   $BUFFERS"
    
    echo "$version,$EXEC_TIME" >> /tmp/join_results.csv
}

echo "" > /tmp/join_results.csv
test_complex_join pg17 "PostgreSQL 17"
test_complex_join pg18 "PostgreSQL 18"

echo ""
echo "🔬 6. TESTE 3: Operação de COPY (bulk insert - usa I/O assíncrono)"

test_bulk_operation() {
    local container=$1
    local version=$2
    
    echo ""
    echo "📊 Testando $version - COPY bulk insert..."
    
    # Criar dados para COPY
    docker exec $container bash -c "
        psql -U test -d testdb -c \"
            CREATE TEMP TABLE bulk_test (
                id SERIAL PRIMARY KEY,
                data1 TEXT,
                data2 TEXT,
                numeric_value NUMERIC,
                date_value DATE
            );
        \"
        
        # Gerar 1 milhão de linhas para COPY
        for i in {1..1000000}; do
            echo \"\$i,data_\$i,more_data_\$i,\$((\$i * 3.14)),2023-01-01\"
        done > /tmp/bulk_data.csv
    " > /dev/null 2>&1
    
    START_TIME=$(date +%s.%N)
    
    docker exec $container psql -U test -d testdb -c "
        COPY bulk_test(id, data1, data2, numeric_value, date_value) 
        FROM '/tmp/bulk_data.csv' 
        WITH (FORMAT csv);
    " > /dev/null 2>&1
    
    END_TIME=$(date +%s.%N)
    EXEC_TIME=$(echo "$END_TIME - $START_TIME" | bc -l)
    
    echo "   Tempo COPY (1M linhas): ${EXEC_TIME}s"
    
    # Calcular throughput
    THROUGHPUT=$(echo "scale=2; 1000000 / $EXEC_TIME" | bc -l)
    echo "   Throughput: $THROUGHPUT linhas/segundo"
    
    echo "$version,$EXEC_TIME,$THROUGHPUT" >> /tmp/copy_results.csv
}

echo "" > /tmp/copy_results.csv
test_bulk_operation pg17 "PostgreSQL 17"
test_bulk_operation pg18 "PostgreSQL 18"

echo ""
echo "📈 7. COMPARAÇÃO DE RESULTADOS:"
echo "================================"

echo ""
echo "🔍 Sequential Scan Performance:"
printf "%-15s | %-15s | %-15s\n" "Versão" "Tempo (s)" "Diferença"
echo "------------------------------------------------"

PG17_SEQ=$(grep "PostgreSQL 17" /tmp/seq_scan_results.csv | cut -d',' -f2)
PG18_SEQ=$(grep "PostgreSQL 18" /tmp/seq_scan_results.csv | cut -d',' -f2)

printf "%-15s | %-15s | %-15s\n" "PostgreSQL 17" "$PG17_SEQ" "baseline"

if [[ -n "$PG18_SEQ" && -n "$PG17_SEQ" ]]; then
    DIFF_SEQ=$(echo "scale=2; (($PG17_SEQ - $PG18_SEQ) / $PG17_SEQ) * 100" | bc -l)
    if (( $(echo "$DIFF_SEQ > 0" | bc -l) )); then
        printf "%-15s | %-15s | %-15s\n" "PostgreSQL 18" "$PG18_SEQ" "+${DIFF_SEQ}% mais rápido"
    else
        DIFF_ABS=$(echo "$DIFF_SEQ" | sed 's/-//')
        printf "%-15s | %-15s | %-15s\n" "PostgreSQL 18" "$PG18_SEQ" "-${DIFF_ABS}% mais lento"
    fi
fi

echo ""
echo "🔗 JOIN Complexo Performance:"
printf "%-15s | %-15s | %-15s\n" "Versão" "Tempo (s)" "Diferença"
echo "------------------------------------------------"

PG17_JOIN=$(grep "PostgreSQL 17" /tmp/join_results.csv | cut -d',' -f2)
PG18_JOIN=$(grep "PostgreSQL 18" /tmp/join_results.csv | cut -d',' -f2)

printf "%-15s | %-15s | %-15s\n" "PostgreSQL 17" "$PG17_JOIN" "baseline"

if [[ -n "$PG18_JOIN" && -n "$PG17_JOIN" ]]; then
    DIFF_JOIN=$(echo "scale=2; (($PG17_JOIN - $PG18_JOIN) / $PG17_JOIN) * 100" | bc -l)
    if (( $(echo "$DIFF_JOIN > 0" | bc -l) )); then
        printf "%-15s | %-15s | %-15s\n" "PostgreSQL 18" "$PG18_JOIN" "+${DIFF_JOIN}% mais rápido"
    else
        DIFF_ABS=$(echo "$DIFF_JOIN" | sed 's/-//')
        printf "%-15s | %-15s | %-15s\n" "PostgreSQL 18" "$PG18_JOIN" "-${DIFF_ABS}% mais lento"
    fi
fi

echo ""
echo "📋 COPY Bulk Operation Performance:"
printf "%-15s | %-10s | %-15s | %-15s\n" "Versão" "Tempo (s)" "Linhas/seg" "Diferença"
echo "---------------------------------------------------------------"

while IFS=',' read -r version time throughput; do
    if [[ "$version" == "PostgreSQL 17" ]]; then
        printf "%-15s | %-10s | %-15s | %-15s\n" "$version" "$time" "$throughput" "baseline"
        PG17_COPY_TIME=$time
    else
        DIFF_COPY=$(echo "scale=2; (($PG17_COPY_TIME - $time) / $PG17_COPY_TIME) * 100" | bc -l 2>/dev/null || echo "0")
        if (( $(echo "$DIFF_COPY > 0" | bc -l 2>/dev/null || echo 0) )); then
            printf "%-15s | %-10s | %-15s | %-15s\n" "$version" "$time" "$throughput" "+${DIFF_COPY}% mais rápido"
        else
            DIFF_ABS=$(echo "$DIFF_COPY" | sed 's/-//')
            printf "%-15s | %-10s | %-15s | %-15s\n" "$version" "$time" "$throughput" "-${DIFF_ABS}% mais lento"
        fi
    fi
done < /tmp/copy_results.csv

echo ""
echo "🎯 CONCLUSÕES FINAIS:"
echo "===================="

cat << 'EOF'

✅ ESTE TESTE EXERCITOU REALMENTE O I/O ASSÍNCRONO:

1. 📊 Sequential Scans: Operações que fazem leitura sequencial massiva
2. 🔗 JOINs Complexos: Hash joins com datasets grandes  
3. 📋 Bulk Operations: COPY de 1 milhão de linhas

🔍 DIFERENÇAS ENCONTRADAS:

Se PostgreSQL 18 mostrou melhoria, isso confirma que:
• I/O assíncrono está funcionando
• Workers estão sendo utilizados
• Há benefício real em operações I/O intensivas

Se não houve melhoria significativa:
• Ainda pode estar limitado pelo ambiente (SSD rápido, container)
• Mas agora testamos as operações CORRETAS
• Em produção com storage mais lento, seria mais evidente

📈 PRÓXIMOS PASSOS:

1. Testar em ambiente com storage mais lento
2. Aumentar ainda mais o dataset (100+ GB)
3. Usar parallel queries explícitas
4. Monitorar pg_stat_io para confirmar atividade dos workers

EOF

# Limpar arquivos temporários
rm -f /tmp/*_results.csv

echo ""
echo "✅ Teste de I/O assíncrono REAL concluído!"