#!/bin/bash
"""
SFTP Pipeline Lab - Start Monitoring Script
Inicia el proceso de monitoreo de archivos en segundo plano usando nohup
"""

set -e

SCRIPT_DIR="/opt/scripts"
DATA_DIR="/opt/data"
LOG_FILE="$DATA_DIR/processor.log"
PID_FILE="$DATA_DIR/processor.pid"

echo "=========================================="
echo "Iniciando Monitor de Archivos SFTP Pipeline"
echo "=========================================="

# Verificar si ya hay un proceso corriendo
if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE")
    if ps -p "$OLD_PID" > /dev/null 2>&1; then
        echo "⚠️  Ya hay un proceso de monitoreo corriendo (PID: $OLD_PID)"
        echo "Para detenerlo usa: kill $OLD_PID"
        exit 1
    else
        echo "Removiendo archivo PID obsoleto..."
        rm -f "$PID_FILE"
    fi
fi

# Verificar que el script exista
if [ ! -f "$SCRIPT_DIR/file_processor.py" ]; then
    echo "❌ Error: Script file_processor.py no encontrado en $SCRIPT_DIR"
    exit 1
fi

# Verificar que Python esté instalado
if ! command -v python3 > /dev/null 2>&1; then
    echo "❌ Error: Python3 no está instalado"
    echo "Ejecuta primero el script de configuración: setup_container.sh"
    exit 1
fi

# Verificar que las dependencias estén instaladas
python3 -c "import watchdog, pandas, PIL" 2>/dev/null || {
    echo "❌ Error: Dependencias Python no instaladas"
    echo "Ejecuta primero el script de configuración: setup_container.sh"
    exit 1
}

echo "✅ Verificaciones completadas"

# Crear directorio de logs si no existe
mkdir -p "$DATA_DIR"

# Iniciar el proceso en segundo plano con nohup
echo "🚀 Iniciando proceso de monitoreo..."
nohup python3 "$SCRIPT_DIR/file_processor.py" > "$LOG_FILE" 2>&1 &

# Guardar PID del proceso
echo $! > "$PID_FILE"
MONITOR_PID=$(cat "$PID_FILE")

echo "✅ Monitor iniciado exitosamente!"
echo "   PID del proceso: $MONITOR_PID"
echo "   Log del proceso: $LOG_FILE"
echo "   Archivo PID: $PID_FILE"
echo ""
echo "Para ver logs en tiempo real:"
echo "   tail -f $LOG_FILE"
echo ""
echo "Para detener el monitor:"
echo "   kill $MONITOR_PID"
echo "   # o"
echo "   /opt/scripts/stop_monitoring.sh"
echo ""
echo "=========================================="

# Esperar un momento y verificar que el proceso esté corriendo
sleep 3
if ps -p "$MONITOR_PID" > /dev/null 2>&1; then
    echo "✅ Proceso confirmado corriendo correctamente"
    echo "📁 Monitoreando: /home/testuser/upload/"
else
    echo "❌ Error: El proceso no se inició correctamente"
    echo "Revisa el log: $LOG_FILE"
    exit 1
fi
