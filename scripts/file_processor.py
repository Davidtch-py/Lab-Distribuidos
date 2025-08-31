#!/usr/bin/env python3
"""
SFTP Pipeline Lab - File Processor
Monitorea el directorio upload/ y procesa archivos automáticamente
"""

import os
import sys
import time
import shutil
import logging
import csv
from datetime import datetime
from pathlib import Path
from typing import Dict, Any, Optional

# Importaciones de librerías externas
try:
    from watchdog.observers import Observer
    from watchdog.events import FileSystemEventHandler
    import pandas as pd
    from PIL import Image
    from PIL.ExifTags import TAGS
except ImportError as e:
    print(f"Error importando librerías: {e}")
    print("Asegúrate de que todas las dependencias estén instaladas")
    sys.exit(1)

# Configuración de logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('/opt/data/processor.log'),
        logging.StreamHandler()
    ]
)
logger = logging.getLogger(__name__)

class FileProcessor:
    """Clase principal para procesar archivos"""
    
    def __init__(self, upload_dir: str = "/home/testuser/upload"):
        self.upload_dir = Path(upload_dir)
        self.backup_dir = self.upload_dir / "backup"
        self.rejected_dir = self.upload_dir / "rejected"
        self.output_dir = self.upload_dir / "output"
        
        # Crear directorios si no existen
        self._setup_directories()
        
    def _setup_directories(self):
        """Crear estructura de directorios con permisos adecuados"""
        for directory in [self.backup_dir, self.rejected_dir, self.output_dir]:
            directory.mkdir(exist_ok=True)
            # Configurar permisos: owner puede escribir, grupo y otros solo leer
            os.chmod(directory, 0o755)
            
        logger.info("Estructura de directorios configurada correctamente")
    
    def _generate_timestamp(self) -> str:
        """Generar timestamp para reportes"""
        return datetime.now().strftime("%Y%m%d_%H%M%S")
    
    def _move_file(self, source: Path, destination_dir: Path) -> Path:
        """Mover archivo a directorio destino"""
        timestamp = self._generate_timestamp()
        destination = destination_dir / f"{timestamp}_{source.name}"
        shutil.move(str(source), str(destination))
        logger.info(f"Archivo movido: {source.name} -> {destination}")
        return destination
    
    def _process_csv_sales(self, file_path: Path) -> Dict[str, Any]:
        """Procesar archivo CSV de ventas"""
        try:
            # Leer CSV
            df = pd.read_csv(file_path)
            
            # Validar columnas esperadas
            required_columns = ['fecha', 'producto', 'cantidad', 'precio_unitario']
            missing_columns = [col for col in required_columns if col not in df.columns]
            
            if missing_columns:
                return {
                    'valid': False,
                    'error': f"Columnas faltantes: {missing_columns}",
                    'data': None
                }
            
            # Calcular métricas
            df['total_venta'] = df['cantidad'] * df['precio_unitario']
            
            metrics = {
                'total_filas': len(df),
                'total_ventas': df['total_venta'].sum(),
                'venta_promedio': df['total_venta'].mean(),
                'productos_unicos': df['producto'].nunique(),
                'fecha_inicio': df['fecha'].min(),
                'fecha_fin': df['fecha'].max()
            }
            
            return {
                'valid': True,
                'error': None,
                'data': metrics
            }
            
        except Exception as e:
            return {
                'valid': False,
                'error': f"Error procesando CSV: {str(e)}",
                'data': None
            }
    
    def _process_image_jpg(self, file_path: Path) -> Dict[str, Any]:
        """Procesar imagen JPG y extraer metadatos"""
        try:
            with Image.open(file_path) as img:
                # Información básica
                basic_info = {
                    'formato': img.format,
                    'modo': img.mode,
                    'tamaño': img.size,
                    'ancho': img.width,
                    'alto': img.height
                }
                
                # Extraer EXIF si existe
                exif_data = {}
                if hasattr(img, '_getexif') and img._getexif() is not None:
                    exif = img._getexif()
                    for tag_id, value in exif.items():
                        tag = TAGS.get(tag_id, tag_id)
                        exif_data[tag] = str(value)
                
                return {
                    'valid': True,
                    'error': None,
                    'data': {
                        'info_basica': basic_info,
                        'exif': exif_data,
                        'tamaño_archivo_bytes': file_path.stat().st_size
                    }
                }
                
        except Exception as e:
            return {
                'valid': False,
                'error': f"Error procesando imagen: {str(e)}",
                'data': None
            }
    
    def _generate_report(self, file_name: str, file_type: str, process_result: Dict[str, Any]):
        """Generar reporte de procesamiento"""
        timestamp = self._generate_timestamp()
        report_name = f"reporte_{file_type}_{timestamp}.txt"
        report_path = self.output_dir / report_name
        
        with open(report_path, 'w', encoding='utf-8') as f:
            f.write("=" * 60 + "\n")
            f.write(f"REPORTE DE PROCESAMIENTO - {file_type.upper()}\n")
            f.write("=" * 60 + "\n\n")
            
            f.write(f"Archivo procesado: {file_name}\n")
            f.write(f"Fecha y hora: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n")
            f.write(f"Tipo de archivo: {file_type}\n")
            f.write(f"Estado: {'VÁLIDO' if process_result['valid'] else 'RECHAZADO'}\n\n")
            
            if process_result['valid'] and process_result['data']:
                data = process_result['data']
                
                if file_type == 'csv_ventas':
                    f.write("RESUMEN DE VENTAS\n")
                    f.write("-" * 30 + "\n")
                    f.write(f"Total de registros: {data['total_filas']}\n")
                    f.write(f"Total de ventas: ${data['total_ventas']:,.2f}\n")
                    f.write(f"Venta promedio: ${data['venta_promedio']:,.2f}\n")
                    f.write(f"Productos únicos: {data['productos_unicos']}\n")
                    f.write(f"Período: {data['fecha_inicio']} a {data['fecha_fin']}\n")
                    
                elif file_type == 'imagen_jpg':
                    info = data['info_basica']
                    f.write("METADATOS DE IMAGEN\n")
                    f.write("-" * 30 + "\n")
                    f.write(f"Formato: {info['formato']}\n")
                    f.write(f"Modo de color: {info['modo']}\n")
                    f.write(f"Dimensiones: {info['ancho']} x {info['alto']} px\n")
                    f.write(f"Tamaño del archivo: {data['tamaño_archivo_bytes']} bytes\n")
                    
                    if data['exif']:
                        f.write("\nDATOS EXIF:\n")
                        for key, value in data['exif'].items():
                            f.write(f"{key}: {value}\n")
            else:
                f.write(f"ERROR: {process_result['error']}\n")
            
            f.write("\n" + "=" * 60 + "\n")
        
        logger.info(f"Reporte generado: {report_name}")
        
        # Configurar permisos del reporte
        os.chmod(report_path, 0o644)
    
    def process_file(self, file_path: Path):
        """Procesar un archivo según su tipo"""
        logger.info(f"Procesando archivo: {file_path.name}")
        
        file_extension = file_path.suffix.lower()
        
        if file_extension == '.csv':
            # Procesar como archivo de ventas
            result = self._process_csv_sales(file_path)
            
            if result['valid']:
                # Mover a backup
                self._move_file(file_path, self.backup_dir)
                self._generate_report(file_path.name, 'csv_ventas', result)
                logger.info(f"Archivo CSV procesado exitosamente: {file_path.name}")
            else:
                # Mover a rejected
                self._move_file(file_path, self.rejected_dir)
                self._generate_report(file_path.name, 'csv_ventas', result)
                logger.warning(f"Archivo CSV rechazado: {file_path.name} - {result['error']}")
                
        elif file_extension in ['.jpg', '.jpeg']:
            # Procesar como imagen
            result = self._process_image_jpg(file_path)
            
            if result['valid']:
                # Mover a backup
                self._move_file(file_path, self.backup_dir)
                self._generate_report(file_path.name, 'imagen_jpg', result)
                logger.info(f"Imagen procesada exitosamente: {file_path.name}")
            else:
                # Mover a rejected
                self._move_file(file_path, self.rejected_dir)
                self._generate_report(file_path.name, 'imagen_jpg', result)
                logger.warning(f"Imagen rechazada: {file_path.name} - {result['error']}")
        else:
            # Tipo de archivo no soportado
            self._move_file(file_path, self.rejected_dir)
            result = {
                'valid': False,
                'error': f"Tipo de archivo no soportado: {file_extension}",
                'data': None
            }
            self._generate_report(file_path.name, 'desconocido', result)
            logger.warning(f"Archivo no soportado rechazado: {file_path.name}")

class FileMonitorHandler(FileSystemEventHandler):
    """Handler para eventos del sistema de archivos"""
    
    def __init__(self, processor: FileProcessor):
        self.processor = processor
        
    def on_created(self, event):
        """Ejecutar cuando se crea un nuevo archivo"""
        if not event.is_directory:
            file_path = Path(event.src_path)
            
            # Esperar un momento para asegurar que el archivo esté completamente copiado
            time.sleep(2)
            
            # Verificar que el archivo no esté en subdirectorios
            if file_path.parent == self.processor.upload_dir:
                logger.info(f"Nuevo archivo detectado: {file_path.name}")
                self.processor.process_file(file_path)

def main():
    """Función principal"""
    logger.info("Iniciando monitor de archivos SFTP Pipeline Lab...")
    
    # Crear procesador
    processor = FileProcessor()
    
    # Configurar monitor
    event_handler = FileMonitorHandler(processor)
    observer = Observer()
    observer.schedule(event_handler, str(processor.upload_dir), recursive=False)
    
    # Iniciar monitoreo
    observer.start()
    logger.info(f"Monitoreando directorio: {processor.upload_dir}")
    
    try:
        while True:
            time.sleep(10)  # Verificar cada 10 segundos
            logger.debug("Monitor activo...")
    except KeyboardInterrupt:
        logger.info("Deteniendo monitor...")
        observer.stop()
    
    observer.join()
    logger.info("Monitor detenido")

if __name__ == "__main__":
    main()
