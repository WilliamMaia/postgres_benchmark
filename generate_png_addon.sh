#!/bin/bash

# Verificar se Python está disponível para gerar gráfico PNG
generate_png_chart() {
    if command -v python3 &> /dev/null; then
        echo "📈 Gerando gráfico PNG adicional..."
        
        cat > temp_chart_generator.py << EOF
import matplotlib.pyplot as plt
import numpy as np

# Dados do benchmark
versions = [$(printf '"%s",' "${VERSIONS[@]}" | sed 's/,$//'))]
tps_data = [$(printf '%s,' "${TPS_VALUES[@]}" | sed 's/,$//'))]
latency_data = [$(printf '%s,' "${LATENCY_VALUES[@]}" | sed 's/,$//'))]

# Criar figura com subplots
fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(15, 6))

# Gráfico TPS
colors = ['#3498db', '#e74c3c', '#2ecc71']
bars = ax1.bar(versions, tps_data, color=colors)
ax1.set_title('TPS (Transações Por Segundo)', fontsize=14, fontweight='bold')
ax1.set_ylabel('TPS')
ax1.grid(True, alpha=0.3)

# Adicionar valores nas barras
for bar, value in zip(bars, tps_data):
    height = bar.get_height()
    ax1.text(bar.get_x() + bar.get_width()/2., height + height*0.01,
             f'{value:.1f}', ha='center', va='bottom', fontweight='bold')

# Gráfico Latência
line = ax2.plot(versions, latency_data, marker='o', linewidth=3, markersize=8, color='#e74c3c')
ax2.set_title('Latência Média (ms)', fontsize=14, fontweight='bold')
ax2.set_ylabel('Latência (ms)')
ax2.grid(True, alpha=0.3)

# Adicionar valores nos pontos
for i, value in enumerate(latency_data):
    ax2.text(i, value + value*0.02, f'{value}ms', ha='center', va='bottom', fontweight='bold')

plt.tight_layout()
plt.suptitle('Benchmark PostgreSQL - Comparação de Performance', fontsize=16, fontweight='bold', y=1.02)
plt.savefig('${HTML_REPORT%.html}.png', dpi=300, bbox_inches='tight')
plt.close()

print("✅ Gráfico PNG salvo como: ${HTML_REPORT%.html}.png")
EOF

        python3 temp_chart_generator.py
        rm temp_chart_generator.py
    else
        echo "⚠️  Python3 não encontrado. Gráfico PNG não será gerado."
        echo "   Para gerar PNG, instale: pip install matplotlib"
    fi
}

# Chamar a função no final do script principal
echo "Função generate_png_chart criada. Adicione esta chamada ao final do script principal."