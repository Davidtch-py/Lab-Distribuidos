# SFTP Pipeline Lab - Makefile
# Comandos comunes para gestión del proyecto

.PHONY: help build start stop setup monitor-start monitor-stop test clean logs extract-reports status

# Configuración
CONTAINER_NAME := sftp-server
PROJECT_NAME := sftp-pipeline-lab

help: ## Mostrar ayuda
	@echo "SFTP Pipeline Lab - Comandos Disponibles:"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-20s\033[0m %s\n", $$1, $$2}'
	@echo ""

build: ## Construir y levantar el contenedor
	@echo "🏗️  Construyendo contenedor SFTP..."
	docker-compose up -d
	@echo "✅ Contenedor levantado"

start: build setup ## Iniciar todo el sistema (build + setup + monitor)
	@echo "🚀 Iniciando sistema completo..."
	$(MAKE) monitor-start
	@echo "✅ Sistema iniciado completamente"

stop: ## Detener todo el sistema
	@echo "🛑 Deteniendo sistema..."
	-docker exec $(CONTAINER_NAME) /opt/scripts/stop_monitoring.sh 2>/dev/null
	docker-compose down
	@echo "✅ Sistema detenido"

setup: ## Configurar entorno del contenedor
	@echo "⚙️  Configurando entorno del contenedor..."
	chmod +x scripts/*.sh host_scripts/*.sh
	./scripts/setup_container.sh
	@echo "✅ Configuración completada"

monitor-start: ## Iniciar solo el monitor de archivos
	@echo "🔍 Iniciando monitor de archivos..."
	docker exec $(CONTAINER_NAME) /opt/scripts/start_monitoring.sh
	@echo "✅ Monitor iniciado"

monitor-stop: ## Detener solo el monitor de archivos
	@echo "🛑 Deteniendo monitor de archivos..."
	docker exec $(CONTAINER_NAME) /opt/scripts/stop_monitoring.sh
	@echo "✅ Monitor detenido"

test: ## Ejecutar pruebas con archivos de ejemplo
	@echo "🧪 Ejecutando pruebas..."
	@echo "📤 Subiendo archivo CSV de ejemplo..."
	scp -P 2222 examples/ventas_ejemplo.csv testuser@localhost:/upload/ || echo "❌ Error subiendo CSV"
	@echo "⏳ Esperando procesamiento..."
	sleep 5
	@echo "📊 Verificando procesamiento..."
	docker exec $(CONTAINER_NAME) ls -la /home/testuser/upload/backup/ || true
	docker exec $(CONTAINER_NAME) ls -la /home/testuser/upload/output/ || true
	@echo "✅ Prueba completada"

extract-reports: ## Extraer reportes del contenedor al host
	@echo "📤 Extrayendo reportes..."
	./host_scripts/extract_reports.sh

logs: ## Ver logs del sistema
	@echo "📋 Logs del contenedor:"
	docker-compose logs --tail=20 $(CONTAINER_NAME)
	@echo ""
	@echo "📋 Logs del monitor:"
	docker exec $(CONTAINER_NAME) tail -10 /opt/data/processor.log 2>/dev/null || echo "No hay logs del monitor"

status: ## Ver estado del sistema
	@echo "=== ESTADO DEL SISTEMA ==="
	@echo ""
	@echo "📦 Contenedor:"
	@docker ps --filter name=$(CONTAINER_NAME) --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || echo "❌ Contenedor no encontrado"
	@echo ""
	@echo "🔍 Monitor:"
	@if docker exec $(CONTAINER_NAME) test -f /opt/data/processor.pid 2>/dev/null; then \
		PID=$$(docker exec $(CONTAINER_NAME) cat /opt/data/processor.pid); \
		if docker exec $(CONTAINER_NAME) ps -p $$PID > /dev/null 2>&1; then \
			echo "✅ Monitor corriendo (PID: $$PID)"; \
		else \
			echo "❌ Monitor no está corriendo"; \
		fi \
	else \
		echo "❌ Archivo PID no existe"; \
	fi
	@echo ""
	@echo "📁 Directorios:"
	@docker exec $(CONTAINER_NAME) sh -c 'ls -la /home/testuser/upload/ 2>/dev/null | grep -E "(backup|rejected|output)" | wc -l' 2>/dev/null | xargs -I {} echo "   {} directorios configurados"
	@echo ""
	@echo "📊 Estadísticas:"
	@docker exec $(CONTAINER_NAME) sh -c 'echo "   Archivos en backup: $$(ls /home/testuser/upload/backup/ 2>/dev/null | wc -l)"' 2>/dev/null || true
	@docker exec $(CONTAINER_NAME) sh -c 'echo "   Archivos rechazados: $$(ls /home/testuser/upload/rejected/ 2>/dev/null | wc -l)"' 2>/dev/null || true
	@docker exec $(CONTAINER_NAME) sh -c 'echo "   Reportes generados: $$(ls /home/testuser/upload/output/ 2>/dev/null | wc -l)"' 2>/dev/null || true

clean: ## Limpiar todo (contenedores, volúmenes, imágenes)
	@echo "🧹 Limpiando sistema..."
	@read -p "⚠️  Esto eliminará TODOS los datos. ¿Continuar? (y/N): " -n 1 -r; \
	echo ""; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		echo "🗑️  Eliminando contenedores y volúmenes..."; \
		docker-compose down -v; \
		echo "🗑️  Eliminando imágenes..."; \
		docker-compose down --rmi all; \
		echo "🗑️  Limpiando sistema Docker..."; \
		docker system prune -f; \
		echo "✅ Limpieza completada"; \
	else \
		echo "❌ Limpieza cancelada"; \
	fi

restart: stop start ## Reiniciar todo el sistema

debug: ## Entrar en modo debug en el contenedor
	@echo "🐛 Entrando en modo debug..."
	docker exec -it $(CONTAINER_NAME) sh

# Comandos de desarrollo
dev-logs: ## Ver logs en tiempo real
	docker-compose logs -f $(CONTAINER_NAME)

dev-monitor-logs: ## Ver logs del monitor en tiempo real
	docker exec $(CONTAINER_NAME) tail -f /opt/data/processor.log

dev-shell: ## Abrir shell en el contenedor
	docker exec -it $(CONTAINER_NAME) sh

# Comandos de testing específicos
test-csv: ## Probar solo con archivo CSV
	@echo "🧪 Probando procesamiento de CSV..."
	scp -P 2222 examples/ventas_ejemplo.csv testuser@localhost:/upload/
	@echo "⏳ Esperando procesamiento (10s)..."
	sleep 10
	$(MAKE) extract-reports

test-invalid: ## Probar con archivo inválido
	@echo "🧪 Probando archivo inválido..."
	echo "contenido de prueba" > /tmp/test_invalid.txt
	scp -P 2222 /tmp/test_invalid.txt testuser@localhost:/upload/
	@echo "⏳ Esperando procesamiento (5s)..."
	sleep 5
	$(MAKE) extract-reports
	rm -f /tmp/test_invalid.txt
