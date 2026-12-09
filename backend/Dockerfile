# ============================================================================
# Dockerfile para Servidor Backend Dart - UDI ESCOM (DAMN-20271)
# Compila un binario nativo AOT ultraligero (< 30 MB RAM)
# ============================================================================
FROM dart:stable AS build

WORKDIR /app
COPY pubspec.* ./
RUN dart pub get

COPY bin ./bin
COPY lib ./lib
RUN dart pub get --offline && dart compile exe bin/server.dart -o bin/udi_escom_server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/* \
    && useradd -r -u 10001 -s /usr/sbin/nologin udiuser
WORKDIR /app
COPY --from=build /app/bin/udi_escom_server /app/bin/udi_escom_server
RUN chown -R udiuser:udiuser /app
USER udiuser

EXPOSE 8080
CMD ["/app/bin/udi_escom_server"]
