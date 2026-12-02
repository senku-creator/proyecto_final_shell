#!/bin/bash
# Script: 01_backup_diario.sh - Sistema de copias de seguridad
# Autor: Huaman Laime & Quijandria Chavez - Noviembre 2026

# Configuración robusta
set -o pipefail
set -o posix

# Colores
VERDE='\033[0;32m' ROJO='\033[0;31m' AMARILLO='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'

# Rutas
RUTA="$(cd "$(dirname "$0")/.." && pwd)"
BACKUPS="$RUTA/backups"
REPORTES="$RUTA/reportes"
LOGS="$RUTA/logs"
FECHA=$(date +"%Y%m%d_%H%M%S")

# Directorios clave a respaldar
DIRS=("/etc" "/home" "/var/log")

# Función: Inicializar
init() {
    mkdir -p "$BACKUPS" "$REPORTES" "$LOGS"
}

# Función: Registrar log
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOGS/backup.log"
}

# Función: Crear backup de un directorio
backup_dir() {
    local dir="$1"
    local nombre=$(basename "$dir")
    local archivo="$BACKUPS/${nombre}_${FECHA}.tar.gz"

    if [[ ! -d "$dir" ]]; then
        echo -e "${ROJO}✗ El directorio $dir no existe${NC}"
        log "ERROR: Directorio no encontrado: $dir"
        return 1
    fi

    echo -e "${AMARILLO}Creando backup de: $dir ...${NC}"
    tar -czf "$archivo" --ignore-failed-read -C "$(dirname "$dir")" "$nombre" 2>/dev/null

    if [[ -f "$archivo" ]]; then
        local tamano=$(du -h "$archivo" | cut -f1)
        echo -e "${VERDE}✓ Backup realizado con éxito: $archivo ($tamano)${NC}"
        log "Backup exitoso: $nombre ($tamano)"
        return 0
    else
        echo -e "${ROJO}✗ Error al crear el backup de $dir${NC}"
        log "ERROR: Fallo al crear backup de $dir"
        return 1
    fi
}

# Función: Ejecutar backup automático (llamado por cron)
ejecutar_backup_auto() {
    FECHA=$(date +"%Y%m%d_%H%M%S")
    log "=== Inicio de backup automatizado ==="
    for d in "${DIRS[@]}"; do
        backup_dir "$d"
    done
    log "=== Fin de backup automatizado ==="
}

# Función: Programar backup automático con cron
programar_backup() {
    echo ""
    echo -e "${AMARILLO}=== PROGRAMAR BACKUP AUTOMATIZADO ===${NC}"
    echo ""
    echo "Seleccione la frecuencia de ejecución:"
    echo ""
    echo "1) Todos los días a medianoche (00:00)"
    echo "2) Todos los días a las 6:00 AM"
    echo "3) Todos los días a las 10:00 PM"
    echo "4) Todos los lunes a medianoche (semanal)"
    echo "5) Primer día de cada mes a medianoche (mensual)"
    echo "6) Personalizado (usted define la hora)"
    echo ""
    echo -n "Opción (1-6): "
    read -r opcion
    
    local cron_expr=""
    local descripcion=""
    local ruta_script=$(realpath "$0")
    
    case $opcion in
        1) cron_expr="0 0 * * *"; descripcion="Todos los días a medianoche (00:00)" ;;
        2) cron_expr="0 6 * * *"; descripcion="Todos los días a las 6:00 AM" ;;
        3) cron_expr="0 22 * * *"; descripcion="Todos los días a las 10:00 PM" ;;
        4) cron_expr="0 0 * * 1"; descripcion="Todos los lunes a medianoche (semanal)" ;;
        5) cron_expr="0 0 1 * *"; descripcion="Primer día de cada mes a medianoche (mensual)" ;;
        6)
            echo ""
            echo "Formato: minuto hora día_del_mes mes día_de_la_semana"
            echo "Ejemplo: '30 2 * * *' = Todos los días a las 2:30 AM"
            echo ""
            echo -n "Ingrese la expresión cron: "
            read -r cron_expr
            descripcion="Personalizado: $cron_expr"
            ;;
        *)
            echo -e "${ROJO}Opción inválida${NC}"
            read -p "Presione Enter para continuar..."
            return
            ;;
    esac
    
    echo ""
    echo -e "${CYAN}=== RESUMEN DE LA PROGRAMACIÓN ===${NC}"
    echo "Script: $ruta_script"
    echo "Frecuencia: $descripcion"
    echo "Directorios a respaldar:"
    for d in "${DIRS[@]}"; do
        echo "  - $d"
    done
    echo ""
    echo -n "¿Confirmar programación? (s/n): "
    read -r confirmar
    
    if [[ "$confirmar" == "s" || "$confirmar" == "S" ]]; then
        # Agregar al crontab
        (crontab -l 2>/dev/null | grep -v "$ruta_script"; echo "$cron_expr $ruta_script --auto") | crontab -
        echo ""
        echo -e "${VERDE}✓ Backup automatizado programado exitosamente${NC}"
        echo -e "${VERDE}  Se ejecutará: $descripcion${NC}"
        log "Backup automatizado programado: $descripcion"
        
        # Verificar que se guardó
        echo ""
        echo "Tareas programadas actualmente:"
        crontab -l | grep "$ruta_script"
    else
        echo -e "${AMARILLO}Programación cancelada${NC}"
    fi
    
    read -p "Presione Enter para continuar..."
}

# Función: Menú
menu() {
    clear
    echo "╔══════════════════════════════════════╗"
    echo "║   SISTEMA DE BACKUP DIARIO           ║"
    echo "╚══════════════════════════════════════╝"
    echo ""
    echo "1) Programar BACKUP AUTOMATIZADO"
    echo "2) BACKUP en directorio específico"
    echo "3) Validar integridad de los backups"
    echo "4) Generar reportes"
    echo "5) Ver logs de BACKUP AUTOMATIZADO"
    echo "6) Salir"
    echo ""
    echo -n "Opción: "
}

# Función principal
main() {
    # Si se ejecuta con --auto, es llamado por cron
    if [[ "${1:-}" == "--auto" ]]; then
        init
        ejecutar_backup_auto
        exit 0
    fi
    
    init

    while true; do
        menu
        read -r op

        case $op in
            1)
                programar_backup
                ;;
            2)
                echo ""
                echo -e "${AMARILLO}=== BACKUP EN DIRECTORIO ESPECÍFICO ===${NC}"
                echo ""
                echo -n "Ingrese la ruta del directorio: "
                read -r d
                echo ""
                if [[ -z "$d" ]]; then
                    echo -e "${ROJO}✗ Error: La ruta no puede estar vacía${NC}"
                else
                    backup_dir "$d"
                fi
                ;;
            3)
                echo ""
                echo -e "${AMARILLO}=== VALIDAR INTEGRIDAD DE LOS BACKUPS ===${NC}"
                echo ""
                local hay_backups=false
                local todos_ok=true
                for f in "$BACKUPS"/*.tar.gz; do
                    if [[ -f "$f" ]]; then
                        hay_backups=true
                        local nombre=$(basename "$f")
                        if gzip -t "$f" 2>/dev/null; then
                            echo -e "${VERDE}✓ Integridad de backup BIEN: $nombre${NC}"
                        else
                            echo -e "${ROJO}✗ Integridad de backup MAL: $nombre${NC}"
                            todos_ok=false
                        fi
                    fi
                done
                if [[ "$hay_backups" == false ]]; then
                    echo -e "${AMARILLO}No hay backups para validar${NC}"
                else
                    echo ""
                    if [[ "$todos_ok" == true ]]; then
                        echo -e "${VERDE}✓ Todos los backups tienen integridad correcta${NC}"
                    else
                        echo -e "${ROJO}⚠ Algunos backups tienen problemas de integridad${NC}"
                    fi
                fi
                ;;
            4)
                echo ""
                echo -e "${AMARILLO}=== GENERAR REPORTE ===${NC}"
                echo ""
                local arch="$REPORTES/reporte_${FECHA}.txt"
                {
                    echo "=== REPORTE DE BACKUP ==="
                    echo "Fecha: $(date '+%d/%m/%Y %H:%M:%S')"
                    echo "Usuario: $(whoami)"
                    echo "Servidor: $(hostname)"
                    echo ""
                    echo "BACKUPS EXISTENTES:"
                    echo "-------------------"
                    ls -lh "$BACKUPS"/*.tar.gz 2>/dev/null || echo "No hay backups"
                    echo ""
                    echo "ESPACIO UTILIZADO:"
                    du -sh "$BACKUPS"
                    echo ""
                    echo "TAREAS PROGRAMADAS (CRON):"
                    echo "--------------------------"
                    crontab -l 2>/dev/null | grep "$(realpath "$0")" || echo "No hay backups programados"
                } > "$arch"
                echo -e "${VERDE}✓ Reporte generado exitosamente${NC}"
                echo -e "${CYAN}  Ruta: $arch${NC}"
                log "Reporte generado: $arch"
                ;;
            5)
                echo ""
                echo -e "${AMARILLO}=== LOGS DE BACKUP AUTOMATIZADO ===${NC}"
                echo ""
                if [[ -f "$LOGS/backup.log" ]]; then
                    echo "Últimos registros de actividad:"
                    echo "-------------------------------"
                    tail -n 30 "$LOGS/backup.log"
                else
                    echo "No hay logs disponibles"
                fi
                ;;
            6)
                echo ""
                echo -e "${VERDE}Saliendo del sistema de backup...${NC}"
                sleep 1
                exit 0
                ;;
            *)
                echo ""
                echo -e "${ROJO}Opción inválida. Ingrese un número del 1 al 6.${NC}"
                sleep 2
                ;;
        esac

        echo ""
        read -p "Presione Enter para continuar..."
    done
}

main "$@"
