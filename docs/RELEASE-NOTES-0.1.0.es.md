# palimPC1512 0.1.0

Esta es la primera versión de palimPC1512, y es experimental. Recrea el Amstrad PC1512 de 1986 en placas SiDi y MiSTer.

## Qué incluye

- 8086 a 8 MHz, con 512 o 640 KiB de RAM.
- El vídeo del PC1512, con su modo de 640x200 y 16 colores, en monitor de color o monocromo.
- Disquetera A: de 360 KiB y una B: opcional de 720 o 360 KiB.
- Disco duro opcional de 10 o 20 MB.
- Teclado, ratón, reloj y altavoz. La configuración y el reloj se guardan en un fichero.
- AdLib, 2 MB de EMS y sonidos de las unidades, opcionales.
- Solo en MiSTer: 8087, Sound Blaster 2.0 y MPU-401 en modo UART, opcionales.

## Qué hace falta

El core no lleva ROM. La BIOS y el generador de caracteres los tienes que aportar tú. Para usar un disco duro necesitas además la ROM de su controladora, y para la Sound Blaster, la imagen de su DSP. En [SETUP.md](SETUP.md), en inglés, están los nombres, los tamaños y dónde va cada fichero. El paquete trae imágenes de disco duro en blanco y un fichero de configuración en blanco.

## Límites conocidos

### Discos

No cambies el disquete mientras una copia está en marcha. DOS puede no darse cuenta y seguir escribiendo en el nuevo, como previsiblemente pasaría en un PC1512 real. En una prueba con una versión que dejaba la unidad vacía 3 segundos, ocurrió en 2 cambios de 12. Cuando el PC haya terminado puedes cambiarlo; espera después unos 5 segundos, porque la unidad queda vacía 4. Si DOS da un error a mitad de una copia, vuelve a poner el disco anterior, espera otra vez y contesta Reintentar. Si contestas Abandonar con el disco nuevo en la unidad, DOS puede estropear el directorio de ese disco.

Cambiar o quitar la imagen de C: reinicia el PC. Si la tarjeta SD se queda parada más de unos dos segundos, DOS puede mostrar un error de disco. Elige Reintentar: el core sigue funcionando y no hace falta volver a cargarlo. En la SiDi esto solo se ha simulado.

Con `Disk timing` en `Fast` se oye el motor de la disquetera, pero no los pasos del cabezal.

### Ficheros de ROM

El core acepta el fichero de la BIOS por su tamaño y no detecta si está dañado. En la SiDi pasa lo mismo con la ROM de la controladora del disco duro y con el generador de caracteres.

### Teclado, memoria y velocidad

Ctrl+Alt+Supr solo funciona con el Supr del teclado numérico, porque el teclado Amstrad tiene otra tecla de borrar.

Un reinicio sin apagar no borra los registros de página de la placa EMS. No se sabe qué hacían las placas de la época.

En MiSTer, dos pruebas de CPU de TOPBENCH tardan entre un 6 y un 7 % más que en un PC1512 real.

El core no es exacto ciclo a ciclo, y el 8087 no está completo. Algunos detalles pequeños siguen lo que esperan los programas, porque no se ha encontrado un documento que los describa. Las dos placas pasan las comprobaciones de tiempos de su compilación, que no es lo mismo que una prueba en la placa: el [README](../README.md), en inglés, cuenta qué se ha probado.

## Bitstreams

Compilaciones del 30 de diciembre de 2026. SHA-256:

- SiDi: `fe797d7b3887bd69f41afd3f1c2d68ce3983ae79476bf3983f0d0e73b42e4c5c`
- MiSTer: `35b8ca2d572d7367697080146b6a0cb87eef6f63fec9c39870af84396cbd186d`

Licencia: GPL-3.0-or-later; las partes de otros autores conservan la suya, que figura en [NOTICE.md](../NOTICE.md). No tiene relación con Amstrad.
