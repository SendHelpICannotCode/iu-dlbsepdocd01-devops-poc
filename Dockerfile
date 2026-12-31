# Basis-Image per Digest gepinnt (oeffentliches Image, kein Account noetig)
FROM python@sha256:2dafa4c95926379dcc636436837cce19e084c7c42cf65f141e011529febca06e
ARG APP_VERSION=v1
ENV APP_VERSION=${APP_VERSION} PORT=8080 PYTHONUNBUFFERED=1
WORKDIR /app
# Quelldatei ist 640, Container-User muss lesen koennen
COPY --chmod=644 app.py .
RUN adduser -D poc
USER poc
EXPOSE 8080
HEALTHCHECK --interval=2s --start-period=5s --timeout=2s --retries=10 \
  CMD python3 -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/health', timeout=2)"
CMD ["python3", "app.py"]
