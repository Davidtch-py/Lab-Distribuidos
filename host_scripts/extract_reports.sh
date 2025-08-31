#!/bin/bash
"""
SFTP Pipeline Lab - Report Extraction Script
Extrae reportes del contenedor SFTP al sistema host usando docker cp
"""

set -e

# Configuración
CONTAINER_NAME="sftp-server"
CONTAINER_OUTPUT_DIR="/home/testuser/upload/output"
HOST_REPORTS_DIR="$HOME/sftp-reports"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

echo "=========================================="
echo "SFTP Pipeline Lab - Extracción de Reportes"
echo "=========================================="

# Función para logging
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

# Verificar que el contenedor esté corriendo
if ! docker ps --format "table {{.Names}}" | grep -q "^${CONTAINER_NAME}$"; then
    echo "❌ Error: El contenedor '$CONTAINER_NAME' no está corriendo"
    echo "Inicia el contenedor con: docker-compose up -d"
    exit 1
fi

log "✅ Contenedor verificado"

# Crear directorio de reportes en el host si no existe
mkdir -p "$HOST_REPORTS_DIR"
log "📁 Directorio de reportes: $HOST_REPORTS_DIR"

# Verificar si hay reportes en el contenedor
log "🔍 Verificando reportes disponibles en el contenedor..."
AVAILABLE_REPORTS=$(docker exec "$CONTAINER_NAME" sh -c "ls $CONTAINER_OUTPUT_DIR/*.txt 2>/dev/null | wc -l" || echo "0")

if [ "$AVAILABLE_REPORTS" -eq 0 ]; then
    echo "⚠️  No se encontraron reportes en el contenedor"
    echo "   Directorio verificado: $CONTAINER_OUTPUT_DIR"
    echo "   Asegúrate de que el monitor esté corriendo y haya procesado archivos"
    exit 0
fi

log "📊 Encontrados $AVAILABLE_REPORTS reportes"

# Crear directorio timestampeado para esta extracción
EXTRACTION_DIR="$HOST_REPORTS_DIR/extraccion_$TIMESTAMP"
mkdir -p "$EXTRACTION_DIR"

# Copiar todos los reportes del contenedor al host
log "📤 Copiando reportes del contenedor al host..."
docker cp "$CONTAINER_NAME:$CONTAINER_OUTPUT_DIR/." "$EXTRACTION_DIR/"

# Verificar que se copiaron correctamente
COPIED_FILES=$(ls "$EXTRACTION_DIR"/*.txt 2>/dev/null | wc -l || echo "0")

if [ "$COPIED_FILES" -eq 0 ]; then
    echo "❌ Error: No se pudieron copiar los reportes"
    rmdir "$EXTRACTION_DIR" 2>/dev/null || true
    exit 1
fi

log "✅ $COPIED_FILES reportes copiados exitosamente"

# Mostrar resumen de archivos copiados
echo ""
echo "📋 RESUMEN DE EXTRACCIÓN:"
echo "   Reportes extraídos: $COPIED_FILES"
echo "   Directorio destino: $EXTRACTION_DIR"
echo ""
echo "📁 Archivos copiados:"
ls -la "$EXTRACTION_DIR"

echo ""
echo "🔍 Para ver el contenido de un reporte:"
echo "   cat \"$EXTRACTION_DIR/[nombre_reporte].txt\""
echo ""
echo "📊 Para ver todos los reportes:"
echo "   ls -la \"$EXTRACTION_DIR\""
echo ""

# Opcional: Crear un resumen de todos los reportes
SUMMARY_FILE="$EXTRACTION_DIR/resumen_extraccion_$TIMESTAMP.txt"
{
    echo "=============================================="
    echo "RESUMEN DE EXTRACCIÓN DE REPORTES"
    echo "=============================================="
    echo "Fecha de extracción: $(date)"
    echo "Contenedor fuente: $CONTAINER_NAME"
    echo "Directorio fuente: $CONTAINER_OUTPUT_DIR"
    echo "Directorio destino: $EXTRACTION_DIR"
    echo "Total de reportes: $COPIED_FILES"
    echo ""
    echo "ARCHIVOS EXTRAÍDOS:"
    echo "==================="
    ls -la "$EXTRACTION_DIR" | grep "\.txt$" | awk '{print $9, "-", $5, "bytes", "-", $6, $7, $8}'
    echo ""
    echo "=============================================="
} > "$SUMMARY_FILE"

log "📝 Resumen creado: $SUMMARY_FILE"

echo "=========================================="
echo "✅ Extracción completada exitosamente"
echo "=========================================="
