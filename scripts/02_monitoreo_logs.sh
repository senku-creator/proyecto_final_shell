#!/bin/bash
# Script: 02_monitoreo_logs.sh - Monitoreo de logs con alertas
# Autor: Huaman Laime & Quijandria Chavez - Noviembre 2026

# Configuración robusta
set -o pipefail
set -o posix

# Colores
VERDE='\033[0;32m' ROJO='\033[0;31m' AMARILLO='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'

# Rutas
RUTA="$(cd "$(dirname "$0")/.." && pwd)"
REPORTES="$RUTA/reportes"
FECHA=$(date +"%Y%m%d_%H%M%S")

# Logs a monitorear
LOGS=("/var/log/syslog" "/var/log/auth.log" "/var/log/kern.log")

# Palabras clave
CRITICOS=("error" "failed" "critical" "denied")
SEGURIDAD=("Failed password" "Invalid user" "Accepted password")

# Función: Verificar permisos
check_perms() {
    for log in "${LOGS[@]}"; do
        [[ -r "$log" ]] || { echo -e "${ROJO}✗ Sin permisos: $log${NC}"; echo "Use: sudo $0"; exit 1; }
    done
    echo -e "${VERDE}✓ Permisos OK${NC}"
}

# Función: Analizar eventos críticos
analizar() {
    echo -e "${AMARILLO}Analizando eventos críticos...${NC}"
    local total=0
    
    for log in "${LOGS[@]}"; do
        [[ -f "$log" ]] || continue
        local count=$(grep -icE "$(IFS='|'; echo "${CRITICOS[*]}")" "$log" 2>/dev/null || echo 0)
        echo -e "  $(basename "$log"): ${ROJO}$count eventos${NC}"
        total=$((total + count))
    done
    
    echo -e "\n${CYAN}Total: $total eventos críticos${NC}"
    
    # Guardar reporte
    {
        echo "=== REPORTE EVENTOS CRÍTICOS ==="
        echo "Fecha: $(date)"
        echo "Total: $total"
    } > "$REPORTES/alertas_${FECHA}.txt"
    
    echo -e "${VERDE}✓ Reporte guardado${NC}"
}

# Función: Monitorear seguridad
seguridad() {
    local auth="/var/log/auth.log"
    [[ -f "$auth" ]] || { echo -e "${ROJO}✗ No existe $auth${NC}"; return; }
    
    echo -e "${CYAN}=== ESTADÍSTICAS DE SEGURIDAD ===${NC}"
    echo "Intentos fallidos: $(grep -c 'Failed password' "$auth" 2>/dev/null || echo 0)"
    echo "Usuarios inválidos: $(grep -c 'Invalid user' "$auth" 2>/dev/null || echo 0)"
    echo "Accesos exitosos: $(grep -c 'Accepted password' "$auth" 2>/dev/null || echo 0)"
    
    echo -e "\n${AMARILLO}Últimos 10 eventos:${NC}"
    grep -E "$(IFS='|'; echo "${SEGURIDAD[*]}")" "$auth" 2>/dev/null | tail -10
}

# Función: Ver todos los logs del sistema (resumido)
ver_todos_logs() {
    echo ""
    echo -e "${AMARILLO}=== RESUMEN DE TODOS LOS LOGS DEL SISTEMA ===${NC}"
    echo ""
    
    echo -e "${CYAN}1) INFORMACIÓN DE CADA LOG:${NC}"
    echo "------------------------------------"
    
    for log in "${LOGS[@]}"; do
        if [[ -f "$log" ]] && [[ -r "$log" ]]; then
            local nombre=$(basename "$log")
            local lineas=$(wc -l < "$log" 2>/dev/null || echo "0")
            local tamano=$(du -h "$log" 2>/dev/null | cut -f1)
            local modificado=$(stat -c "%y" "$log" 2>/dev/null | cut -d'.' -f1)
            echo -e "${VERDE}  Log: $nombre${NC}"
            echo "    Líneas: $lineas | Tamaño: $tamano | Última modificación: $modificado"
        else
            echo -e "${ROJO}  Log no disponible: $(basename "$log")${NC}"
        fi
    done
    
    echo ""
    echo -e "${CYAN}2) ÚLTIMOS 20 EVENTOS DEL SISTEMA (syslog):${NC}"
    echo "------------------------------------"
    
    local syslog="/var/log/syslog"
    if [[ -f "$syslog" ]] && [[ -r "$syslog" ]]; then
        tail -n 20 "$syslog" | while read -r linea; do
            if echo "$linea" | grep -qiE "error|critical|emergency"; then
                echo -e "${ROJO}  [CRÍTICO] $linea${NC}"
            elif echo "$linea" | grep -qiE "warning|warn"; then
                echo -e "${AMARILLO}  [ADVERTENCIA] $linea${NC}"
            elif echo "$linea" | grep -qiE "failed|denied"; then
                echo -e "${CYAN}  [FALLO] $linea${NC}"
            else
                echo -e "${VERDE}  [INFO] $linea${NC}"
            fi
        done
    else
        echo -e "${ROJO}  No se puede acceder a syslog${NC}"
    fi
    
    echo ""
    echo -e "${CYAN}3) RESUMEN DE SEGURIDAD (auth.log):${NC}"
    echo "------------------------------------"
    
    local auth="/var/log/auth.log"
    if [[ -f "$auth" ]] && [[ -r "$auth" ]]; then
        echo "  Intentos de login fallidos: $(grep -c 'Failed password' "$auth" 2>/dev/null || echo 0)"
        echo "  Usuarios inválidos: $(grep -c 'Invalid user' "$auth" 2>/dev/null || echo 0)"
        echo "  Accesos exitosos: $(grep -c 'Accepted password' "$auth" 2>/dev/null || echo 0)"
        echo "  Comandos sudo ejecutados: $(grep -c 'sudo:' "$auth" 2>/dev/null || echo 0)"
    else
        echo "  No se puede acceder a auth.log"
    fi
    
    echo ""
    echo -e "${CYAN}4) RESUMEN DEL KERNEL (kern.log):${NC}"
    echo "------------------------------------"
    
    local kern="/var/log/kern.log"
    if [[ -f "$kern" ]] && [[ -r "$kern" ]]; then
        echo "  Últimos 5 eventos del kernel:"
        tail -n 5 "$kern" | while read -r linea; do
            echo -e "${VERDE}    $linea${NC}"
        done
    else
        echo "  No se puede acceder a kern.log"
    fi
}

# Función: Menú
menu() {
    clear
    echo "╔══════════════════════════════════════╗"
    echo "║   MONITOREO DE LOGS                  ║"
    echo "╚══════════════════════════════════════╝"
    echo ""
    echo "1) Analizar eventos críticos"
    echo "2) Monitorear seguridad"
    echo "3) Ver todos los logs (resumen del sistema)"
    echo "4) Ver alertas guardadas"
    echo "5) Salir"
    echo ""
    echo -n "Opción: "
}

# Función principal
main() {
    mkdir -p "$REPORTES"
    check_perms
    
    while true; do
        menu
        read -r op
        
        case $op in
            1) analizar ;;
            2) seguridad ;;
            3) ver_todos_logs ;;
            4) ls -lh "$REPORTES"/alertas_*.txt 2>/dev/null || echo "Sin alertas" ;;
            5) echo "Saliendo..."; exit 0 ;;
            *) echo -e "${ROJO}Opción inválida${NC}"; sleep 1 ;;
        esac
        read -p "Enter..."
    done
}

main "$@"
