#!/bin/bash

# Script completo: Configuração e execução de benchmark PostgreSQL do zero

echo "🚀 SETUP COMPLETO E BENCHMARK POSTGRESQL"
echo "========================================"
echo "Este script irá:"
echo "  1. Limpar ambiente anterior"
echo "  2. Configurar PostgreSQL 15, 17 e 18"
echo "  3. Executar benchmark completo"
echo "  4. Gerar relatório HTML"
echo ""

DB_USER="test"
DB_PASS="test"
DB_NAME="testdb"

# Função para limpeza completa
cleanup_environment() {
    echo "🧹 1. Limpando ambiente anterior..."
    
    # Parar e remover containers
    docker-compose down -v 2>/dev/null || true
    
    # Remover volumes órfãos se houver
    docker volume prune -f 2>/dev/null || true
    
    # Limpar diretórios locais antigos se existirem
    rm -rf pg15_data pg17_data pg18_data 2>/dev/null || true
    
    echo "✅ Ambiente limpo"
}

# Função para verificar configurações
check_config_files() {
    echo "🔧 2. Verificando arquivos de configuração..."
    
    # Verificar se arquivos de configuração existem
    if [[ ! -f "postgresql15.conf" || ! -f "postgresql17.conf" || ! -f "postgresql18.conf" ]]; then
        echo "❌ Arquivos de configuração não encontrados. Criando..."
        create_config_files
    else
        echo "✅ Arquivos de configuração encontrados"
    fi
}

# Função para criar arquivos de configuração
create_config_files() {
    echo "📝 Criando arquivos de configuração PostgreSQL..."
    
    # PostgreSQL 15 (sem I/O assíncrono)
    cat > postgresql15.conf << 'EOF'
listen_addresses = '*'
shared_buffers = 512MB
work_mem = 64MB

# PostgreSQL 15 não tem suporte a I/O assíncrono moderno
# Configurações básicas de performance
effective_io_concurrency = 16
random_page_cost = 1.1
seq_page_cost = 1.0

# Logging
logging_collector = on
log_directory = '/var/lib/postgresql/data/log'
log_filename = 'postgresql.log'
log_statement = 'none'
EOF

    # PostgreSQL 17 (I/O assíncrono desabilitado)
    cat > postgresql17.conf << 'EOF'
listen_addresses = '*'
shared_buffers = 512MB
work_mem = 64MB

# PostgreSQL 17 com I/O assíncrono desabilitado para comparação
effective_io_concurrency = 16
random_page_cost = 1.1
seq_page_cost = 1.0

# Logging
logging_collector = on
log_directory = '/var/lib/postgresql/data/log'
log_filename = 'postgresql.log'
log_statement = 'none'
EOF

    # PostgreSQL 18 (I/O assíncrono habilitado e otimizado)
    cat > postgresql18.conf << 'EOF'
listen_addresses = '*'
shared_buffers = 512MB
work_mem = 64MB

# Configuração de I/O assíncrono otimizada no PostgreSQL 18
io_method = worker
io_workers = 8
io_max_concurrency = 128
effective_io_concurrency = 32
maintenance_io_concurrency = 32

# Otimizações adicionais para I/O
random_page_cost = 1.1
seq_page_cost = 1.0

# Logging
logging_collector = on
log_directory = '/var/lib/postgresql/data/log'
log_filename = 'postgresql.log'
log_statement = 'none'
EOF

    echo "✅ Arquivos de configuração criados"
}

# Função para verificar docker-compose.yml
check_docker_compose() {
    echo "🐳 3. Verificando docker-compose.yml..."
    
    if [[ ! -f "docker-compose.yml" ]]; then
        echo "📝 Criando docker-compose.yml..."
        create_docker_compose
    else
        echo "✅ docker-compose.yml encontrado"
    fi
}

# Função para criar docker-compose.yml
create_docker_compose() {
    cat > docker-compose.yml << 'EOF'
services:
  pg15:
    image: postgres:15
    container_name: pg15
    ports:
      - "54315:5432"
    environment:
      POSTGRES_USER: test
      POSTGRES_PASSWORD: test
      POSTGRES_DB: testdb
    volumes:
      - pg15_data:/var/lib/postgresql/data
      - ./postgresql15.conf:/etc/postgresql/postgresql.conf
    command: postgres -c config_file=/etc/postgresql/postgresql.conf

  pg17:
    image: postgres:17
    container_name: pg17
    ports:
      - "54317:5432"
    environment:
      POSTGRES_USER: test
      POSTGRES_PASSWORD: test
      POSTGRES_DB: testdb
    volumes:
      - pg17_data:/var/lib/postgresql/data
      - ./postgresql17.conf:/etc/postgresql/postgresql.conf
    command: postgres -c config_file=/etc/postgresql/postgresql.conf

  pg18:
    image: postgres:18
    container_name: pg18
    ports:
      - "54318:5432"
    environment:
      POSTGRES_USER: test
      POSTGRES_PASSWORD: test
      POSTGRES_DB: testdb
    volumes:
      - pg18_data:/var/lib/postgresql/data
      - ./postgresql18.conf:/etc/postgresql/postgresql.conf
    command: postgres -c config_file=/etc/postgresql/postgresql.conf

volumes:
  pg15_data:
  pg17_data:
  pg18_data:
EOF
}

# Função para iniciar containers
start_containers() {
    echo "🚀 4. Iniciando containers PostgreSQL..."
    
    # Iniciar containers
    docker-compose up -d
    
    echo "⏳ Aguardando containers ficarem prontos..."
    sleep 15
    
    # Verificar se estão rodando
    echo "📊 Status dos containers:"
    docker ps -f name=pg --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
    
    # Verificar conectividade
    echo "🔍 Testando conectividade..."
    for container in pg15 pg17 pg18; do
        echo -n "  $container: "
        if docker exec $container pg_isready -U test >/dev/null 2>&1; then
            echo "✅ OK"
        else
            echo "❌ Falha"
            return 1
        fi
    done
}

# Função para verificar configurações específicas
verify_configurations() {
    echo "🔍 5. Verificando configurações específicas..."
    
    echo "PostgreSQL 15:"
    docker exec pg15 psql -U test -d postgres -c "SELECT version();" 2>/dev/null | head -3
    
    echo "PostgreSQL 17:"
    docker exec pg17 psql -U test -d postgres -c "SELECT version();" 2>/dev/null | head -3
    
    echo "PostgreSQL 18 (I/O Assíncrono):"
    docker exec pg18 psql -U test -d postgres -c "SELECT version();" 2>/dev/null | head -3
    docker exec pg18 psql -U test -d postgres -c "SELECT name, setting FROM pg_settings WHERE name IN ('io_method', 'io_workers', 'io_max_concurrency');" 2>/dev/null
    
    echo "✅ Configurações verificadas"
}

# Função para executar benchmark
run_benchmark() {
    echo "📊 6. Executando benchmark completo..."
    
    if [[ -f "benchmark.sh" ]]; then
        echo "🚀 Executando benchmark rápido..."
        ./benchmark.sh intensive 80
    else
        echo "❌ Script de benchmark não encontrado"
        return 1
    fi
}

# Função para mostrar resultados
show_results() {
    echo "📈 7. Resultados do benchmark:"
    echo ""
    
    # Mostrar relatórios gerados
    ./manage_reports.sh list
    
    echo ""
    echo "🎯 Para abrir o relatório mais recente:"
    echo "   ./manage_reports.sh open"
}

# Executar processo completo
main() {
    cleanup_environment
    check_config_files
    check_docker_compose
    start_containers
    verify_configurations
    run_benchmark
    show_results
    
    echo ""
    echo "✅ Setup completo e benchmark concluído!"
    echo "🌐 Relatórios disponíveis na pasta 'reports/'"
}

# Verificar se usuário quer continuar
echo "⚠️  Este script irá remover todos os containers e dados PostgreSQL existentes."
echo "Continuar? (y/N)"
read -r response

if [[ "$response" =~ ^[Yy]$ ]]; then
    main
else
    echo "❌ Operação cancelada"
    exit 0
fi