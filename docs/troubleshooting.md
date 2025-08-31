# Troubleshooting - SFTP Pipeline Lab

## Problemas Comunes y Soluciones

### 1. Contenedor No Inicia

#### Síntomas
- `docker-compose up -d` falla
- Contenedor se detiene inmediatamente
- Error de puerto en uso

#### Diagnóstico
```bash
# Ver logs del contenedor
docker-compose logs sftp-server

# Verificar puertos en uso
lsof -i :2222
netstat -tlnp | grep 2222

# Verificar estado de Docker
docker system info
```

#### Soluciones
```bash
# Problema: Puerto ocupado
sudo lsof -ti:2222 | xargs sudo kill -9  # Liberar puerto
# O cambiar puerto en docker-compose.yml

# Problema: Permisos de Docker
sudo chmod 666 /var/run/docker.sock

# Problema: Espacio insuficiente
docker system prune -af  # Limpiar Docker
```

### 2. No Se Puede Conectar via SFTP

#### Síntomas
- `Connection refused` al conectar
- Timeout en conexión SFTP
- Autenticación falla

#### Diagnóstico
```bash
# Verificar que contenedor esté corriendo
docker ps | grep sftp-server

# Probar conectividad
nc -zv localhost 2222

# Verificar logs SSH
docker exec sftp-server cat /var/log/auth.log
```

#### Soluciones
```bash
# Reiniciar contenedor
docker-compose restart sftp-server

# Verificar credenciales
# Usuario: testuser, Contraseña: testpass, Puerto: 2222

# Conectar con debug
sftp -v -P 2222 testuser@localhost

# Recrear contenedor
docker-compose down && docker-compose up -d
```

### 3. Python No Se Instala Correctamente

#### Síntomas
- Error "python3: command not found"
- pip3 no funciona
- Fallan las dependencias

#### Diagnóstico
```bash
# Verificar Python en contenedor
docker exec sftp-server which python3
docker exec sftp-server python3 --version

# Verificar repositorios Alpine
docker exec sftp-server cat /etc/apk/repositories
```

#### Soluciones
```bash
# Reinstalar Python manualmente
docker exec sftp-server sh -c '
    apk update
    apk add --no-cache python3 py3-pip python3-dev
    ln -sf /usr/bin/python3 /usr/bin/python
    pip3 install --upgrade pip
'

# Si persiste el error, recrear contenedor
docker-compose down -v
docker-compose up -d
./scripts/setup_container.sh
```

### 4. Monitor de Archivos No Inicia

#### Síntomas
- start_monitoring.sh falla
- No se detectan archivos nuevos
- Error de dependencias Python

#### Diagnóstico
```bash
# Verificar logs del monitor
docker exec sftp-server cat /opt/data/processor.log

# Verificar dependencias
docker exec sftp-server python3 -c "import watchdog, pandas, PIL"

# Verificar permisos
docker exec sftp-server ls -la /opt/scripts/
```

#### Soluciones
```bash
# Reinstalar dependencias
docker exec sftp-server pip3 install -r /opt/scripts/requirements.txt

# Verificar y corregir permisos
docker exec sftp-server chmod +x /opt/scripts/*.py
docker exec sftp-server chmod +x /opt/scripts/*.sh

# Iniciar manualmente para debug
docker exec -it sftp-server python3 /opt/scripts/file_processor.py
```

### 5. Archivos No Se Procesan

#### Síntomas
- Archivos permanecen en upload/
- No se generan reportes
- Monitor aparenta estar corriendo

#### Diagnóstico
```bash
# Verificar que el monitor esté realmente corriendo
docker exec sftp-server ps aux | grep file_processor

# Ver logs en tiempo real
docker exec sftp-server tail -f /opt/data/processor.log

# Verificar permisos de directorios
docker exec sftp-server ls -la /home/testuser/upload/
```

#### Soluciones
```bash
# Reiniciar monitor
docker exec sftp-server /opt/scripts/stop_monitoring.sh
docker exec sftp-server /opt/scripts/start_monitoring.sh

# Verificar formato de archivos CSV
head examples/ventas_ejemplo.csv

# Procesar archivo manualmente para debug
docker exec sftp-server python3 -c "
from pathlib import Path
import sys
sys.path.append('/opt/scripts')
from file_processor import FileProcessor
processor = FileProcessor()
processor.process_file(Path('/home/testuser/upload/tu_archivo.csv'))
"
```

### 6. Permisos Incorrectos

#### Síntomas
- Usuario SFTP puede eliminar archivos de backup/
- No se pueden crear reportes
- Errores de escritura en logs

#### Diagnóstico
```bash
# Verificar permisos actuales
docker exec sftp-server sh -c '
    echo "=== Upload directory ==="
    ls -la /home/testuser/upload/
    echo "=== Ownership details ==="
    stat /home/testuser/upload/backup
    stat /home/testuser/upload/rejected
    stat /home/testuser/upload/output
'
```

#### Soluciones
```bash
# Reconfigurar permisos
docker exec sftp-server sh -c '
    # Configurar ownership correcto
    chown root:root /home/testuser/upload/backup
    chown root:root /home/testuser/upload/rejected
    chown root:root /home/testuser/upload/output
    
    # Configurar permisos restrictivos
    chmod 755 /home/testuser/upload/backup
    chmod 755 /home/testuser/upload/rejected
    chmod 755 /home/testuser/upload/output
    
    # Upload debe ser escribible para testuser
    chown testuser:testuser /home/testuser/upload
    chmod 755 /home/testuser/upload
'
```

### 7. Reportes No Se Extraen

#### Síntomas
- extract_reports.sh no encuentra archivos
- Docker cp falla
- Reportes vacíos en el host

#### Diagnóstico
```bash
# Verificar reportes en contenedor
docker exec sftp-server ls -la /home/testuser/upload/output/

# Verificar conectividad con contenedor
docker exec sftp-server echo "Contenedor accesible"

# Verificar permisos del script
ls -la host_scripts/extract_reports.sh
```

#### Soluciones
```bash
# Hacer script ejecutable
chmod +x host_scripts/extract_reports.sh

# Extraer manualmente
docker cp sftp-server:/home/testuser/upload/output/ ~/manual_reports/

# Verificar contenido de reportes
docker exec sftp-server cat /home/testuser/upload/output/*.txt
```

## Comandos de Diagnóstico Útiles

### Estado General del Sistema
```bash
#!/bin/bash
echo "=== DIAGNÓSTICO COMPLETO SFTP PIPELINE LAB ==="
echo ""

echo "1. Estado de Docker:"
docker --version
docker-compose --version
echo ""

echo "2. Estado del Contenedor:"
docker ps --filter name=sftp-server --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""

echo "3. Conectividad SFTP:"
timeout 5 nc -z localhost 2222 && echo "✅ Puerto 2222 accesible" || echo "❌ Puerto 2222 no accesible"
echo ""

echo "4. Estado del Monitor:"
if docker exec sftp-server test -f /opt/data/processor.pid; then
    PID=$(docker exec sftp-server cat /opt/data/processor.pid)
    if docker exec sftp-server ps -p $PID > /dev/null 2>&1; then
        echo "✅ Monitor corriendo (PID: $PID)"
    else
        echo "❌ Monitor no está corriendo (PID obsoleto: $PID)"
    fi
else
    echo "❌ Archivo PID no existe"
fi
echo ""

echo "5. Estructura de Directorios:"
docker exec sftp-server ls -la /home/testuser/upload/ 2>/dev/null || echo "❌ Directorios no configurados"
echo ""

echo "6. Logs Recientes:"
docker exec sftp-server tail -3 /opt/data/processor.log 2>/dev/null || echo "❌ No hay logs disponibles"
echo ""

echo "7. Uso de Recursos:"
docker stats sftp-server --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}"
echo ""

echo "=== FIN DEL DIAGNÓSTICO ==="
```

### Reinicio Completo del Sistema
```bash
#!/bin/bash
echo "Reiniciando SFTP Pipeline Lab completamente..."

# 1. Detener monitor si está corriendo
docker exec sftp-server /opt/scripts/stop_monitoring.sh 2>/dev/null || true

# 2. Detener y eliminar contenedor
docker-compose down

# 3. Limpiar volúmenes (OPCIONAL - elimina datos)
read -p "¿Eliminar todos los datos? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    docker-compose down -v
fi

# 4. Recrear contenedor
docker-compose up -d

# 5. Esperar a que inicie
sleep 10

# 6. Reconfigurar
./scripts/setup_container.sh

# 7. Reiniciar monitor
docker exec sftp-server /opt/scripts/start_monitoring.sh

echo "✅ Sistema reiniciado completamente"
```

## Logs y Debugging

### Ubicaciones de Logs
- **Contenedor SFTP:** `docker-compose logs sftp-server`
- **Monitor Python:** `/opt/data/processor.log` (dentro del contenedor)
- **Sistema Alpine:** `/var/log/messages` (dentro del contenedor)

### Aumentar Verbosidad
Para más detalles en los logs, modifica `file_processor.py`:

```python
# Cambiar nivel de logging a DEBUG
logging.basicConfig(
    level=logging.DEBUG,  # Era INFO
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('/opt/data/processor.log'),
        logging.StreamHandler()
    ]
)
```

### Modo Debug Manual
```bash
# Ejecutar procesador en modo interactivo
docker exec -it sftp-server python3 /opt/scripts/file_processor.py

# O ejecutar con debug Python
docker exec -it sftp-server python3 -u /opt/scripts/file_processor.py
```

## Contacto y Soporte

Si los problemas persisten después de seguir esta guía:

1. Crear un issue en el repositorio GitHub
2. Incluir logs relevantes
3. Especificar pasos para reproducir el problema
4. Indicar sistema operativo y versiones de Docker

### Información Útil para Reportes
```bash
# Recopilar información del sistema
{
    echo "=== INFORMACIÓN DEL SISTEMA ==="
    uname -a
    docker --version
    docker-compose --version
    echo ""
    echo "=== ESTADO DEL CONTENEDOR ==="
    docker ps --filter name=sftp-server
    echo ""
    echo "=== LOGS DEL CONTENEDOR ==="
    docker-compose logs --tail=20 sftp-server
    echo ""
    echo "=== LOGS DEL MONITOR ==="
    docker exec sftp-server cat /opt/data/processor.log 2>/dev/null | tail -20
} > diagnostic_report.txt

echo "Reporte de diagnóstico guardado en: diagnostic_report.txt"
```
