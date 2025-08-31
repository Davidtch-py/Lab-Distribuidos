# Guía de Uso - SFTP Pipeline Lab

## Conexión SFTP

### Credenciales de Acceso
- **Host:** `localhost` (o IP del servidor)
- **Puerto:** `2222`
- **Usuario:** `testuser`
- **Contraseña:** `testpass`

### Métodos de Conexión

#### 1. Línea de Comandos (OpenSSH)
```bash
# Conectar interactivamente
sftp -P 2222 testuser@localhost

# Comandos dentro de la sesión SFTP
put archivo_local.csv upload/
ls upload/
quit
```

#### 2. Comando SCP
```bash
# Copiar archivo único
scp -P 2222 archivo.csv testuser@localhost:/upload/

# Copiar múltiples archivos
scp -P 2222 *.jpg testuser@localhost:/upload/
```

#### 3. FileZilla (GUI)
1. Abrir FileZilla
2. Protocolo: SFTP
3. Servidor: localhost
4. Puerto: 2222
5. Usuario: testuser
6. Contraseña: testpass

## Tipos de Archivos Soportados

### 1. Archivos CSV (Ventas)
**Estructura esperada:**
```csv
fecha,producto,cantidad,precio_unitario
2024-01-15,Laptop Dell,2,899.99
2024-01-16,Mouse,5,29.99
```

**Procesamiento:**
- ✅ Validación de columnas requeridas
- 📊 Cálculo de métricas de ventas
- 📁 Movido a `backup/` si es válido
- 📋 Reporte generado en `output/`

### 2. Imágenes JPG/JPEG
**Formatos soportados:**
- `.jpg`
- `.jpeg`

**Procesamiento:**
- ✅ Validación de formato de imagen
- 📷 Extracción de metadatos EXIF
- 📁 Movido a `backup/` si es válido
- 📋 Reporte generado en `output/`

### 3. Archivos No Soportados
- ❌ Movidos automáticamente a `rejected/`
- 📋 Reporte de error generado en `output/`

## Flujo de Procesamiento

### 1. Subida de Archivo
```
📤 Usuario sube archivo via SFTP
      ↓
📂 Archivo llega a /upload/
      ↓
🔍 Monitor detecta nuevo archivo
      ↓
⚙️  Procesamiento automático
```

### 2. Procesamiento
```
🔍 Validación de tipo de archivo
      ↓
📊 Procesamiento según tipo
      ↓ 
✅ Si es válido → backup/
❌ Si es inválido → rejected/
      ↓
📋 Generar reporte en output/
```

### 3. Recuperación de Reportes
```
📊 Reportes en contenedor (output/)
      ↓
🖥️  Script del host extrae reportes
      ↓
📁 Reportes disponibles en ~/sftp-reports/
```

## Comandos Útiles

### Gestión del Monitor
```bash
# Iniciar monitor
docker exec sftp-server /opt/scripts/start_monitoring.sh

# Detener monitor
docker exec sftp-server /opt/scripts/stop_monitoring.sh

# Ver estado del monitor
docker exec sftp-server ps aux | grep file_processor

# Ver logs del monitor
docker exec sftp-server tail -f /opt/data/processor.log
```

### Gestión de Archivos
```bash
# Ver archivos en upload
docker exec sftp-server ls -la /home/testuser/upload/

# Ver archivos procesados (backup)
docker exec sftp-server ls -la /home/testuser/upload/backup/

# Ver archivos rechazados
docker exec sftp-server ls -la /home/testuser/upload/rejected/

# Ver reportes generados
docker exec sftp-server ls -la /home/testuser/upload/output/
```

### Extracción de Reportes
```bash
# Extraer todos los reportes
./host_scripts/extract_reports.sh

# Ver reportes extraídos
ls -la ~/sftp-reports/extraccion_*/

# Leer un reporte específico
cat ~/sftp-reports/extraccion_*/reporte_*.txt
```

## Ejemplos Prácticos

### Ejemplo 1: Procesar Archivo de Ventas
```bash
# 1. Crear archivo de ventas
cat > mi_ventas.csv << EOF
fecha,producto,cantidad,precio_unitario
2024-08-31,Producto A,10,25.50
2024-08-31,Producto B,5,15.99
EOF

# 2. Subir via SFTP
scp -P 2222 mi_ventas.csv testuser@localhost:/upload/

# 3. Esperar procesamiento (unos segundos)
sleep 5

# 4. Verificar que se movió a backup
docker exec sftp-server ls -la /home/testuser/upload/backup/

# 5. Extraer reporte
./host_scripts/extract_reports.sh

# 6. Ver reporte generado
cat ~/sftp-reports/extraccion_*/reporte_csv_ventas_*.txt
```

### Ejemplo 2: Procesar Imagen JPG
```bash
# 1. Tener una imagen JPG
# (usar examples/imagen_ejemplo.jpg o cualquier imagen JPG)

# 2. Subir imagen
scp -P 2222 mi_imagen.jpg testuser@localhost:/upload/

# 3. Verificar procesamiento
docker exec sftp-server ls -la /home/testuser/upload/backup/

# 4. Extraer y ver reporte
./host_scripts/extract_reports.sh
cat ~/sftp-reports/extraccion_*/reporte_imagen_jpg_*.txt
```

### Ejemplo 3: Archivo No Soportado
```bash
# 1. Crear archivo no soportado
echo "contenido de prueba" > archivo_test.txt

# 2. Subir archivo
scp -P 2222 archivo_test.txt testuser@localhost:/upload/

# 3. Verificar que fue rechazado
docker exec sftp-server ls -la /home/testuser/upload/rejected/

# 4. Ver reporte de error
./host_scripts/extract_reports.sh
cat ~/sftp-reports/extraccion_*/reporte_desconocido_*.txt
```

## Monitoreo del Sistema

### Verificar Estado General
```bash
# Script completo de verificación
docker exec sftp-server sh -c '
    echo "=== ESTADO DEL SISTEMA ==="
    echo "Python: $(python3 --version)"
    echo "Pip packages: $(pip3 list | wc -l) instalados"
    echo ""
    echo "=== DIRECTORIOS ==="
    ls -la /home/testuser/upload/
    echo ""
    echo "=== PROCESO MONITOR ==="
    if [ -f /opt/data/processor.pid ]; then
        PID=$(cat /opt/data/processor.pid)
        if ps -p $PID > /dev/null 2>&1; then
            echo "✅ Monitor corriendo (PID: $PID)"
        else
            echo "❌ Monitor no está corriendo"
        fi
    else
        echo "❌ Archivo PID no encontrado"
    fi
    echo ""
    echo "=== LOGS RECIENTES ==="
    tail -5 /opt/data/processor.log 2>/dev/null || echo "No hay logs"
'
```

### Métricas de Rendimiento
```bash
# Ver uso de recursos
docker stats sftp-server --no-stream

# Ver espacio usado por volúmenes
docker system df -v | grep sftp-pipeline-lab

# Ver número de archivos procesados
docker exec sftp-server sh -c '
    echo "Archivos en backup: $(ls /home/testuser/upload/backup/ 2>/dev/null | wc -l)"
    echo "Archivos rechazados: $(ls /home/testuser/upload/rejected/ 2>/dev/null | wc -l)"
    echo "Reportes generados: $(ls /home/testuser/upload/output/ 2>/dev/null | wc -l)"
'
```
