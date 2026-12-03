Proyecto Final Shell Scripting - Automatización Avanzada

Descripción
Conjunto de 3 scripts Bash avanzados para automatización de tareas críticas en servidores Linux.

Integrantes
- Huaman Laime, Brayan Jack
- Quijandria Chavez, Fabrizzio Farid
- Quispe Vilcayaure, David

 Scripts

1. Sistema de Backup Diario (01_backup_diario.sh)
- Backup automatizado de directorios clave
- Validación de integridad
- Generación de reportes
- Programación con cron

 2. Monitoreo de Logs (02_monitoreo_logs.sh)
- Análisis de eventos críticos
- Monitoreo de seguridad
- Resumen completo del sistema

 3. Gestión de Usuarios y Permisos (03_gestion_usuarios.sh)
- Creación de usuarios y grupos
- Asignación de roles
- Gestión de permisos por carpeta

 Requisitos
- Linux (Ubuntu/Debian)
- Permisos de administrador (sudo)

Instalación
```bash
git clone https://github.com/senku-creator/proyecto_final_shell.git
cd proyecto_final_shell
chmod +x scripts/*.sh

## 
sudo ./scripts/01_backup_diario.sh
sudo ./scripts/02_monitoreo_logs.sh
sudo ./scripts/03_gestion_usuarios.sh
