#!/bin/bash
# Script: 03_gestion_usuarios.sh - Gestión de usuarios, grupos y permisos
# Autor: Huaman Laime & Quijandria Chavez - Noviembre 2026

# Configuración robusta
set -o pipefail
set -o posix

# Colores
VERDE='\033[0;32m' ROJO='\033[0;31m' AMARILLO='\033[1;33m' CYAN='\033[0;36m' NC='\033[0m'

# Rutas
RUTA="$(cd "$(dirname "$0")/.." && pwd)"
CARPETA="$RUTA/datos_empresa"

# Grupos base del proyecto
GRUPOS_PROYECTO=("admins" "desarrolladores" "invitados" "auditoria")

# Función: Verificar root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        echo -e "${ROJO}Este script requiere permisos de administrador${NC}"
        echo "Use: sudo $0"
        exit 1
    fi
}

# Función: Inicializar
init() {
    mkdir -p "$CARPETA"
    for g in "${GRUPOS_PROYECTO[@]}"; do
        getent group "$g" >/dev/null 2>&1 || groupadd "$g"
    done
    echo -e "${VERDE}Entorno inicializado${NC}"
}

# Función: Obtener SOLO grupos del proyecto (base + creados por usuario)
obtener_grupos() {
    # Lista de grupos base del proyecto
    for g in "${GRUPOS_PROYECTO[@]}"; do
        echo "$g"
    done
    
    # Agregar grupos creados por el usuario (GID >= 1000)
    # que NO sean usuarios y NO sean grupos base ya listados
    getent group | awk -F: '$3 >= 1000 {print $1}' | while read -r grupo; do
        # Si no es usuario y no está en grupos base, lo agregamos
        if ! grep -q "^${grupo}:" /etc/passwd; then
            if [[ ! " ${GRUPOS_PROYECTO[@]} " =~ " ${grupo} " ]]; then
                echo "$grupo"
            fi
        fi
    done | sort -u
}

# Función: Mostrar grupos numerados
mostrar_grupos() {
    local contador=1
    echo ""
    echo "Grupos disponibles:"
    while read -r grupo; do
        [[ -n "$grupo" ]] && echo "  $contador) $grupo" && contador=$((contador + 1))
    done <<< "$(obtener_grupos)"
    echo ""
}

# Función: 1) Crear usuario
crear_usuario() {
    echo ""
    echo -e "${AMARILLO}=== CREAR USUARIO ===${NC}"
    echo ""
    echo -n "Nombre del usuario: "
    read -r user
    
    if [[ -z "$user" ]]; then
        echo -e "${ROJO}Error: nombre vacio${NC}"
        return
    fi
    
    if id "$user" &>/dev/null; then
        echo -e "${ROJO}Error: el usuario '$user' ya existe${NC}"
        return
    fi
    
    useradd -m -s /bin/bash "$user"
    echo -n "Contraseña: "
    read -s pass
    echo ""
    echo "$user:$pass" | chpasswd
    
    echo ""
    echo "Permisos de carpeta:"
    echo "1) 770 - Control total"
    echo "2) 750 - Lectura y ejecución"
    echo "3) 660 - Lectura/escritura"
    echo -n "Opción (1-3): "
    read -r perm
    
    case $perm in
        1) chmod 770 "$CARPETA" ;;
        2) chmod 750 "$CARPETA" ;;
        3) chmod 660 "$CARPETA" ;;
        *) chmod 750 "$CARPETA" ;;
    esac
    
    chown "$user":"$user" "$CARPETA"
    echo -e "${VERDE}Usuario '$user' creado con permisos: $(ls -ld "$CARPETA" | awk '{print $1, $3":"$4}')${NC}"
}

# Función: 2) Crear grupo
crear_grupo() {
    echo ""
    echo -e "${AMARILLO}=== CREAR GRUPO ===${NC}"
    echo ""
    echo -n "Nombre del nuevo grupo: "
    read -r nombre
    
    if [[ -z "$nombre" ]]; then
        echo -e "${ROJO}Error: nombre vacio${NC}"
        return
    fi
    
    if getent group "$nombre" >/dev/null 2>&1; then
        echo -e "${ROJO}Error: el grupo '$nombre' ya existe${NC}"
        return
    fi
    
    groupadd "$nombre"
    echo -e "${VERDE}Grupo '$nombre' creado${NC}"
    
    echo ""
    echo "Permisos de carpeta:"
    echo "1) 770 - Control total"
    echo "2) 750 - Lectura y ejecución"
    echo "3) 660 - Lectura/escritura"
    echo -n "Opción (1-3): "
    read -r perm
    
    chown root:"$nombre" "$CARPETA"
    case $perm in
        1) chmod 770 "$CARPETA" ;;
        2) chmod 750 "$CARPETA" ;;
        3) chmod 660 "$CARPETA" ;;
        *) chmod 750 "$CARPETA" ;;
    esac
    
    echo -e "${VERDE}Grupo '$nombre' creado con permisos: $(ls -ld "$CARPETA" | awk '{print $1, $3":"$4}')${NC}"
}

# Función: 3) Asignar usuario a grupo
asignar() {
    echo ""
    echo -e "${AMARILLO}=== ASIGNAR USUARIO A GRUPO ===${NC}"
    echo ""
    echo -n "Nombre del usuario: "
    read -r user
    
    if ! id "$user" &>/dev/null; then
        echo -e "${ROJO}Error: el usuario '$user' no existe${NC}"
        return
    fi
    
    echo ""
    echo "Grupos actuales de '$user': $(id -nG "$user")"
    echo ""
    
    mostrar_grupos
    
    echo -n "Número del grupo para asignar: "
    read -r num
    
    local grupo=$(obtener_grupos | sed -n "${num}p")
    
    if [[ -z "$grupo" ]]; then
        echo -e "${ROJO}Número inválido${NC}"
        return
    fi
    
    usermod -aG "$grupo" "$user"
    echo -e "${VERDE}Usuario '$user' asignado al grupo '$grupo'${NC}"
    echo "Grupos actualizados: $(id -nG "$user")"
}

# Función: 4) Ver matriz
ver_matriz() {
    echo ""
    echo -e "${AMARILLO}=== MATRIZ DE USUARIOS Y GRUPOS ===${NC}"
    echo ""
    
    echo -e "${CYAN}1) VISTA POR GRUPOS:${NC}"
    echo "-------------------"
    while read -r grupo; do
        [[ -z "$grupo" ]] && continue
        local miembros=$(getent group "$grupo" | cut -d: -f4)
        [[ -z "$miembros" ]] && miembros="(vacío)"
        echo "  $grupo: $miembros"
    done <<< "$(obtener_grupos)"
    
    echo ""
    echo -e "${CYAN}2) VISTA POR USUARIOS:${NC}"
    echo "-------------------"
    awk -F: '$3 >= 1000 {print $1}' /etc/passwd | while read -r u; do
        echo "  $u -> $(id -nG "$u" 2>/dev/null | tr ' ' ', ')"
    done
    
    echo ""
    echo -e "${CYAN}3) CARPETA Y PERMISOS:${NC}"
    echo "-------------------"
    ls -ld "$CARPETA"
}

# Función: 5) Eliminar usuario o grupo
eliminar() {
    echo ""
    echo -e "${AMARILLO}=== ELIMINAR USUARIO O GRUPO ===${NC}"
    echo ""
    echo "Qué desea eliminar?"
    echo "1) Usuario"
    echo "2) Grupo"
    echo -n "Opción (1-2): "
    read -r tipo
    
    if [[ "$tipo" == "1" ]]; then
        echo -n "Nombre del usuario: "
        read -r user
        
        if ! id "$user" &>/dev/null; then
            echo -e "${ROJO}Error: el usuario '$user' no existe${NC}"
            return
        fi
        
        echo -n "¿Eliminar '$user' y su carpeta home? (s/n): "
        read -r conf
        
        if [[ "$conf" == "s" || "$conf" == "S" ]]; then
            userdel -r "$user"
            echo -e "${VERDE}Usuario '$user' eliminado${NC}"
        else
            echo -e "${AMARILLO}Operación cancelada${NC}"
        fi
        
    elif [[ "$tipo" == "2" ]]; then
        echo ""
        mostrar_grupos
        echo -n "Número del grupo a eliminar: "
        read -r num
        
        local grupo=$(obtener_grupos | sed -n "${num}p")
        
        if [[ -z "$grupo" ]]; then
            echo -e "${ROJO}Número inválido${NC}"
            return
        fi
        
        if [[ "$grupo" =~ ^(admins|desarrolladores|invitados|auditoria)$ ]]; then
            echo -e "${ROJO}No se pueden eliminar los grupos base${NC}"
            return
        fi
        
        local miembros=$(getent group "$grupo" | cut -d: -f4)
        if [[ -n "$miembros" ]]; then
            echo -e "${AMARILLO}El grupo '$grupo' tiene miembros: $miembros${NC}"
            echo -n "¿Eliminar de todos modos? (s/n): "
            read -r conf
            [[ "$conf" != "s" && "$conf" != "S" ]] && return
        fi
        
        echo -n "¿Eliminar grupo '$grupo'? (s/n): "
        read -r conf
        
        if [[ "$conf" == "s" || "$conf" == "S" ]]; then
            groupdel "$grupo"
            echo -e "${VERDE}Grupo '$grupo' eliminado${NC}"
        else
            echo -e "${AMARILLO}Operación cancelada${NC}"
        fi
    else
        echo -e "${ROJO}Opción inválida${NC}"
    fi
}

# Función: Menú
menu() {
    clear
    echo "╔══════════════════════════════════════╗"
    echo "║   GESTIÓN DE USUARIOS Y PERMISOS     ║"
    echo "╚══════════════════════════════════════╝"
    echo ""
    echo "1) Crear usuario"
    echo "2) Crear grupo"
    echo "3) Asignar usuario a grupo"
    echo "4) Ver matriz"
    echo "5) Eliminar usuario o grupo"
    echo "6) Salir"
    echo ""
    echo -n "Opción: "
}

# Función principal
main() {
    check_root
    init
    
    while true; do
        menu
        read -r op
        
        case $op in
            1) crear_usuario ;;
            2) crear_grupo ;;
            3) asignar ;;
            4) ver_matriz ;;
            5) eliminar ;;
            6)
                echo ""
                echo -e "${VERDE}Saliendo...${NC}"
                sleep 1
                exit 0
                ;;
            *)
                echo ""
                echo -e "${ROJO}Opción inválida${NC}"
                sleep 1
                ;;
        esac
        
        echo ""
        read -p "Presione Enter para continuar..."
    done
}

main "$@"
