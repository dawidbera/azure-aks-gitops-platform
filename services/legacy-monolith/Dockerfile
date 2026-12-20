FROM python:3.12-alpine

RUN apk upgrade --no-cache \
    && adduser -D -u 10001 -H appuser

WORKDIR /app
COPY app.py /app/app.py

USER 10001:10001
EXPOSE 8080

CMD ["python", "/app/app.py"]
