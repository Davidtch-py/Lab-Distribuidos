#!/bin/bash
"""
SFTP Pipeline Lab - Stop Monitoring Script
Detiene el proceso de monitoreo de archivos
"""

set -e

DATA_DIR="/opt/data"
PID_FILE="$DATA_DIR/processor.pid"

echo "=========================================="
echo "Deteniendo Monitor de Archivos SFTP Pipeline"
echo "=========================================="

# Verificar si existe el archivo PID
if [ ! -f "$PID_FILE" ]; then
    echo "❌ No se encontró archivo PID. El monitor puede no estar corriendo."
    exit 1
fi

# Leer PID
MONITOR_PID=$(cat "$PID_FILE")

# Verificar si el proceso está corriendo
if ! ps -p "$MONITOR_PID" > /dev/null 2>&1; then
    echo "❌ El proceso con PID $MONITOR_PID no está corriendo"
    rm -f "$PID_FILE"
    exit 1
fi

# Detener el proceso
echo "🛑 Deteniendo proceso (PID: $MONITOR_PID)..."
kill "$MONITOR_PID"

# Esperar a que termine
sleep 2

# Verificar que se detuvo
if ps -p "$MONITOR_PID" > /dev/null 2>&1; then
    echo "⚠️  El proceso no se detuvo normalmente, forzando..."
    kill -9 "$MONITOR_PID"
    sleep 1
fi

# Limpiar archivo PID
rm -f "$PID_FILE"

echo "✅ Monitor detenido exitosamente"
echo "=========================================="
