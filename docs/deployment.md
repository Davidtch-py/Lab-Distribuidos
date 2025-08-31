# Guía de Despliegue - SFTP Pipeline Lab

## Prerequisitos

### Requisitos del Sistema
- Docker Engine 20.10+
- Docker Compose 2.0+
- Cliente SFTP (OpenSSH, FileZilla, etc.)
- Bash shell
- Al menos 2GB de RAM disponible
- 5GB de espacio en disco

### Verificar Instalaciones
```bash
# Verificar Docker
docker --version
docker-compose --version

# Verificar que Docker esté corriendo
docker ps

# Verificar cliente SFTP
sftp -V
```

## Pasos de Despliegue

### 1. Clonar el Repositorio
```bash
git clone https://github.com/[tu-usuario]/sftp-pipeline-lab.git
cd sftp-pipeline-lab
```

### 2. Configurar Permisos de Scripts
```bash
chmod +x scripts/*.sh
chmod +x host_scripts/*.sh
```

### 3. Levantar el Contenedor SFTP
```bash
# Levantar en modo detached
docker-compose up -d

# Verificar que esté corriendo
docker ps | grep sftp-server

# Ver logs del contenedor
docker-compose logs -f sftp-server
```

### 4. Configurar el Entorno del Contenedor
```bash
# Ejecutar script de configuración
./scripts/setup_container.sh

# Verificar la instalación
docker exec sftp-server python3 --version
docker exec sftp-server pip3 list
```

### 5. Iniciar el Monitor de Archivos
```bash
# Iniciar el proceso de monitoreo
docker exec sftp-server /opt/scripts/start_monitoring.sh

# Verificar que esté corriendo
docker exec sftp-server ps aux | grep file_processor
```

### 6. Probar el Sistema
```bash
# Copiar archivo de ejemplo
scp -P 2222 examples/ventas_ejemplo.csv testuser@localhost:/upload/

# Verificar procesamiento
docker exec sftp-server ls -la /home/testuser/upload/output/

# Extraer reportes
./host_scripts/extract_reports.sh
```

## Configuración Avanzada

### Variables de Entorno
Puedes personalizar el comportamiento modificando el `docker-compose.yml`:

```yaml
environment:
  - SFTP_USERS=testuser:testpass:1001
  - TZ=America/Mexico_City  # Zona horaria
```

### Volúmenes Persistentes
Los datos se mantienen en volúmenes Docker. Para backup:

```bash
# Backup de volúmenes
docker run --rm -v sftp-pipeline-lab_uploads:/data -v $(pwd):/backup alpine tar czf /backup/uploads_backup.tar.gz -C /data .

# Restaurar volúmenes
docker run --rm -v sftp-pipeline-lab_uploads:/data -v $(pwd):/backup alpine tar xzf /backup/uploads_backup.tar.gz -C /data
```

### Puertos Personalizados
Para cambiar el puerto SFTP, modifica `docker-compose.yml`:

```yaml
ports:
  - "2222:22"  # Cambiar 2222 por el puerto deseado
```

## Verificación de Despliegue

### 1. Verificar Contenedor
```bash
# Estado del contenedor
docker ps --filter name=sftp-server

# Salud del contenedor
docker inspect sftp-server | grep Health -A 10
```

### 2. Verificar Servicios
```bash
# Verificar servidor SFTP
nc -z localhost 2222 && echo "SFTP accesible" || echo "SFTP no accesible"

# Verificar proceso de monitoreo
docker exec sftp-server cat /opt/data/processor.pid
```

### 3. Verificar Permisos
```bash
docker exec sftp-server sh -c '
    echo "=== Permisos de directorios ==="
    ls -la /home/testuser/upload/
    echo "=== Ownership ==="
    ls -la /home/testuser/upload/ | grep -E "(backup|rejected|output)"
'
```

## Solución de Problemas Comunes

### Contenedor no inicia
```bash
# Ver logs detallados
docker-compose logs sftp-server

# Verificar puertos en uso
lsof -i :2222
netstat -tlnp | grep 2222
```

### Error de permisos
```bash
# Recrear con permisos correctos
docker-compose down
docker volume rm sftp-pipeline-lab_uploads
docker-compose up -d
./scripts/setup_container.sh
```

### Python no instalado
```bash
# Reinstalar Python en el contenedor
docker exec sftp-server sh -c '
    apk update
    apk add --no-cache python3 py3-pip
'
```

### Monitor no inicia
```bash
# Verificar logs
docker exec sftp-server cat /opt/data/processor.log

# Verificar dependencias
docker exec sftp-server python3 -c "import watchdog, pandas, PIL"
```

## Limpieza del Sistema

### Detener Todo
```bash
# Detener monitor
docker exec sftp-server /opt/scripts/stop_monitoring.sh

# Detener contenedor
docker-compose down

# Limpiar volúmenes (CUIDADO: elimina todos los datos)
docker-compose down -v
```

### Limpieza Completa
```bash
# Eliminar imágenes y volúmenes
docker-compose down -v --rmi all

# Limpiar sistema Docker
docker system prune -af
```

## Monitoreo y Logs

### Ver Logs en Tiempo Real
```bash
# Logs del contenedor
docker-compose logs -f sftp-server

# Logs del procesador
docker exec sftp-server tail -f /opt/data/processor.log

# Logs del sistema
docker exec sftp-server dmesg | tail
```

### Estadísticas del Sistema
```bash
# Uso de recursos del contenedor
docker stats sftp-server

# Espacio en disco
docker exec sftp-server df -h

# Procesos corriendo
docker exec sftp-server ps aux
```
