"""Exercise IPv4 loopback and two external requests in a disposable Rinux VM."""
import os
import socket

RESPONSE = b"HTTP/1.0 200 OK\r\nContent-Length: 13\r\n\r\nHTTP_BODY_OK\n"


def respond(server):
    client, _ = server.accept()
    with client:
        data = b""
        while b"\r\n\r\n" not in data:
            chunk = client.recv(4096)
            if not chunk or len(data) + len(chunk) > 8192:
                raise ValueError("invalid test request")
            data += chunk
        if not data.startswith(b"GET / HTTP/1."):
            raise ValueError("unexpected method or path")
        client.sendall(RESPONSE)


def probe():
    # A local round trip checks TCP independently of virtio and host forwarding.
    with socket.socket() as server, socket.socket() as client:
        server.bind(("127.0.0.1", 8001))
        server.listen(1)
        client.settimeout(10)
        client.connect(("127.0.0.1", 8001))
        client.sendall(b"GET / HTTP/1.0\r\n\r\n")
        respond(server)
        data = b""
        while True:
            chunk = client.recv(4096)
            if not chunk:
                break
            data += chunk
        if data != RESPONSE:
            raise ValueError("invalid loopback response")
    os.write(1, b"NET_LOOPBACK_OK\n")

    # The host sends curl requests only after the listen syscall has succeeded.
    with socket.socket() as server:
        server.bind(("0.0.0.0", 8000))
        server.listen(2)
        os.write(1, b"NET_SERVER_UP\n")
        respond(server)
        respond(server)
        os.write(1, b"NET_SERVED=2\n")


if __name__ == "__main__":
    probe()
