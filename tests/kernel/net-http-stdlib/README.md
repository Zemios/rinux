# Servidor HTTP estándar de CPython

`make net-http-stdlib` arranca una VM independiente con virtio-net moderno.
Usa el mismo Python dinámico que `make dynlink`. El invitado crea un único
fichero de prueba y usa el módulo **sin modificar**.

```sh
/usr/bin/python3 -Bu -m http.server 8000 --bind 0.0.0.0 --directory /srv
```

La imagen no hereda la red, claves, hosts ni configuración de resolución del
anfitrión. Su `/etc/nsswitch.conf` contiene `hosts: files` y su `/etc/hosts`
asocia `127.0.0.1` con `localhost`. No depende de DNS externo. QEMU limita
el reenvío al loopback del host. Para usar otro puerto local y ampliar el
tiempo de arranque en emulación por software:

```bash
RINUX_ACCEL=tcg RINUX_HTTP_PORT=18002 RINUX_TIMEOUT=900 make net-http-stdlib
```

El anfitrión hace dos GET independientes con curl. Cada uno debe devolver
200 y un cuerpo de 13 bytes, `HTTP_BODY_OK` seguido de un salto de línea. Además, el invitado debe observar dos accesos, terminar el servidor
con SIGTERM y cerrar la prueba con código cero. El host rechaza un pánico,
un log incompleto o solo una respuesta correcta.

Esta prueba no sustituye a `make net-http`. La otra usa sockets explícitos
y aísla el loopback. Tampoco acredita DNS público, TLS, acceso a Internet ni
conformidad completa de hilos o de la pila de red.
