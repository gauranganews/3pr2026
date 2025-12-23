# Multi-stage build: Frontend + Backend в одном контейнере

# Stage 1: Build Frontend
FROM node:18-alpine AS frontend-build
WORKDIR /app/frontend
COPY frontend/package.json frontend/yarn.lock ./
RUN yarn install --frozen-lockfile
COPY frontend/ ./
RUN yarn build

# Stage 2: Final image with Python backend + static frontend
FROM python:3.11-slim
WORKDIR /app

# Install nginx
RUN apt-get update && apt-get install -y nginx supervisor && rm -rf /var/lib/apt/lists/*

# Copy backend
COPY backend/requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY backend/ ./

# Copy built frontend
COPY --from=frontend-build /app/frontend/build /var/www/html

# Nginx config
RUN echo 'server { \n\
    listen 80; \n\
    location / { \n\
        root /var/www/html; \n\
        try_files $uri $uri/ /index.html; \n\
    } \n\
    location /api { \n\
        proxy_pass http://127.0.0.1:8000; \n\
        proxy_set_header Host $host; \n\
        proxy_set_header X-Real-IP $remote_addr; \n\
    } \n\
}' > /etc/nginx/sites-available/default

# Supervisor config
RUN echo '[supervisord] \n\
nodaemon=true \n\
[program:nginx] \n\
command=nginx -g "daemon off;" \n\
[program:backend] \n\
command=uvicorn server:app --host 127.0.0.1 --port 8000 \n\
directory=/app' > /etc/supervisor/conf.d/app.conf

EXPOSE 80
CMD ["supervisord", "-c", "/etc/supervisor/supervisord.conf"]
