# Sincronización POSIX diferencial

`make threads` compila una vez una sonda Linux x86-64 estática con
`gcc -pthread`, la ejecuta de forma nativa y copia ese mismo ejecutable
al initramfs de Rinux. Ambas salidas deben cumplir el protocolo completo
y los códigos de salida. `make threads-host` no arranca Rinux.

Los tres casos comprueban propiedades distintas.

- Un trabajador recibe `EBUSY` al intentar el mutex ocupado, luego lo
  adquiere y ve el estado que el padre cambió antes de liberarlo.
- El padre espera a que el trabajador libere el mutex al entrar en la
  condición. Envía la señal, y `pthread_join` confirma el valor compartido.
- La espera sin señal usa un plazo monotónico y termina con `ETIMEDOUT`
  después del plazo, no antes.

El host limita el tiempo; un bloqueo, salida incompleta o pánico no
cuenta como éxito. La [evidencia en QEMU TCG](../../evidence/threads-2026-12-16.txt)
no certifica todas las primitivas, prioridades, multinúcleo ni rendimiento.
