# SFTP Pipeline Lab - Laboratorio de Procesamiento de Archivos Automatizado

## Descripción

Este proyecto implementa un pipeline automatizado de procesamiento de archivos utilizando un servidor SFTP dockerizado. El sistema monitorea archivos entrantes, los procesa automáticamente y genera reportes según el tipo de archivo recibido.

## Características Principales

- 🐳 Contenedor SFTP basado en Alpine Linux
- 🔍 Monitoreo automático de archivos con Python
- 📊 Procesamiento de archivos CSV (ventas) e imágenes JPG
- 🔒 Sistema de permisos seguro
- 📋 Generación automática de reportes
- 🔄 Proceso persistente en segundo plano
- 📤 Script de recuperación de reportes desde el host

## Estructura del Proyecto

```
sftp-pipeline-lab/
├── README.md
├── docker-compose.yml
├── scripts/
│   ├── setup_container.sh      # Configuración inicial del contenedor
│   ├── file_processor.py       # Script principal de monitoreo
│   ├── requirements.txt        # Dependencias Python
│   └── start_monitoring.sh     # Script para iniciar el proceso
├── host_scripts/
│   └── extract_reports.sh      # Script para extraer reportes al host
├── examples/
│   ├── ventas_ejemplo.csv      # Archivo de ejemplo para testing
│   └── imagen_ejemplo.jpg      # Imagen de ejemplo para testing
└── docs/
    ├── deployment.md           # Guía de despliegue
    ├── usage.md               # Guía de uso
    └── troubleshooting.md     # Solución de problemas
```

## Quick Start

### Opción 1: Usando Makefile (Recomendado)
```bash
# Clonar el repositorio
git clone https://github.com/[tu-usuario]/sftp-pipeline-lab.git
cd sftp-pipeline-lab

# Iniciar todo el sistema automáticamente
make start

# Probar con archivo de ejemplo
make test-csv

# Ver estado del sistema
make status
```

### Opción 2: Paso a Paso Manual
1. **Clonar el repositorio:**
   ```bash
   git clone https://github.com/[tu-usuario]/sftp-pipeline-lab.git
   cd sftp-pipeline-lab
   ```

2. **Levantar el contenedor SFTP:**
   ```bash
   docker-compose up -d
   ```

3. **Configurar el entorno dentro del contenedor:**
   ```bash
   ./scripts/setup_container.sh
   ```

4. **Iniciar el monitoreo:**
   ```bash
   docker exec sftp-server /opt/scripts/start_monitoring.sh
   ```

5. **Probar con archivos de ejemplo:**
   ```bash
   # Copiar archivo CSV de prueba
   scp -P 2222 examples/ventas_ejemplo.csv testuser@localhost:/upload/
   
   # Extraer reportes generados
   ./host_scripts/extract_reports.sh
   ```

## Requisitos

- Docker y Docker Compose
- Cliente SFTP (para testing)
- Bash (para scripts del host)

## Usuarios SFTP

- **Usuario:** `testuser`
- **Contraseña:** `testpass`
- **Puerto SFTP:** `2222`

## Funcionalidades

### Procesamiento de Archivos CSV (Ventas)
- Valida archivos `.csv` con estructura de ventas
- Calcula totales de ganancias
- Genera reporte de resumen en `output/`

### Procesamiento de Imágenes JPG
- Valida archivos `.jpg`
- Extrae metadatos de la imagen
- Genera reporte de metadatos en `output/`

### Sistema de Directorios
- `upload/` - Directorio de entrada para archivos
- `backup/` - Archivos válidos procesados
- `rejected/` - Archivos inválidos o no soportados
- `output/` - Reportes generados

## Comandos Útiles

### Comandos Makefile
```bash
make help              # Ver todos los comandos disponibles
make start             # Iniciar todo el sistema
make stop              # Detener todo el sistema
make status            # Ver estado del sistema
make test              # Ejecutar pruebas
make extract-reports   # Extraer reportes
make logs              # Ver logs
make clean             # Limpiar todo (¡cuidado!)
```

### Gestión Manual
```bash
# Ver logs en tiempo real
docker exec sftp-server tail -f /opt/data/processor.log

# Estado del monitor
docker exec sftp-server ps aux | grep file_processor

# Conectar via SFTP
sftp -P 2222 testuser@localhost

# Ver archivos procesados
docker exec sftp-server ls -la /home/testuser/upload/backup/
```

## Arquitectura del Sistema

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   Cliente SFTP  │───▶│  Servidor SFTP   │───▶│  Monitor Python │
│   (Usuario)     │    │  (Puerto 2222)   │    │  (Watchdog)     │
└─────────────────┘    └──────────────────┘    └─────────────────┘
                                ▲                        │
                                │                        ▼
                                │               ┌─────────────────┐
                                │               │  Procesamiento  │
                                │               │   de Archivos   │
                                │               └─────────────────┘
                                │                        │
                                │                        ▼
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│  Reportes Host  │◀───│  Docker CP       │◀───│   Directorios   │
│  ~/sftp-reports │    │  (Extracción)    │    │ backup/rejected │
└─────────────────┘    └──────────────────┘    │    /output      │
                                                └─────────────────┘
```

## Contribución

1. Fork el proyecto
2. Crea una feature branch (`git checkout -b feature/nueva-funcionalidad`)
3. Commit tus cambios (`git commit -am 'Agregar nueva funcionalidad'`)
4. Push a la branch (`git push origin feature/nueva-funcionalidad`)
5. Crear Pull Request

## Licencia

MIT License - ver archivo LICENSE para detalles.

## Autor

Desarrollado como parte del laboratorio de automatización de procesos con Docker y Python.
