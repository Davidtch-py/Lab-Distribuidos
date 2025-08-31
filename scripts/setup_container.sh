#!/bin/bash
"""
SFTP Pipeline Lab - Container Setup Script
Configura el entorno Python y estructura de directorios dentro del contenedor
"""

set -e  # Salir si hay errores

echo "=========================================="
echo "SFTP Pipeline Lab - Configuración Inicial"
echo "=========================================="

# Función para logging
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# Ejecutar dentro del contenedor
docker exec sftp-server sh -c '
    set -e
    
    echo "Actualizando paquetes del sistema..."
    apk update
    
    echo "Instalando Python y pip..."
    apk add --no-cache python3 py3-pip python3-dev gcc musl-dev linux-headers
    
    echo "Creando enlace simbólico para python..."
    ln -sf /usr/bin/python3 /usr/bin/python
    
    echo "Actualizando pip..."
    pip3 install --upgrade pip
    
    echo "Creando directorios de datos..."
    mkdir -p /opt/data
    mkdir -p /opt/logs
    
    echo "Configurando permisos de directorios..."
    # Crear estructura si no existe
    mkdir -p /home/testuser/upload/backup
    mkdir -p /home/testuser/upload/rejected  
    mkdir -p /home/testuser/upload/output
    
    # Configurar permisos restrictivos para backup, rejected y output
    # El usuario SFTP no puede eliminar archivos de estos directorios
    chown root:root /home/testuser/upload/backup
    chown root:root /home/testuser/upload/rejected
    chown root:root /home/testuser/upload/output
    
    chmod 755 /home/testuser/upload/backup    # rwx r-x r-x
    chmod 755 /home/testuser/upload/rejected  # rwx r-x r-x
    chmod 755 /home/testuser/upload/output    # rwx r-x r-x
    
    # El directorio upload debe permanecer escribible para el usuario SFTP
    chown testuser:testuser /home/testuser/upload
    chmod 755 /home/testuser/upload
    
    echo "Instalando dependencias Python..."
    pip3 install -r /opt/scripts/requirements.txt
    
    echo "Configurando permisos de scripts..."
    chmod +x /opt/scripts/*.py
    chmod +x /opt/scripts/*.sh
    
    echo "Creando directorio de logs..."
    touch /opt/data/processor.log
    chmod 666 /opt/data/processor.log
    
    echo "Configuración completada exitosamente!"
'

log "Configuración del contenedor completada"
echo "=========================================="
echo "El contenedor está listo para procesar archivos"
echo "Usa: docker exec sftp-server /opt/scripts/start_monitoring.sh"
echo "=========================================="
