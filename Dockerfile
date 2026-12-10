FROM node:20-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY tsconfig*.json vite.config.ts index.html ./
COPY src ./src
COPY public ./public
RUN npm run build

FROM mcr.microsoft.com/azurelinux/base/nginx:1.30.6-2-azl3.0.20261120
RUN version="$(rpm -q --qf '%{VERSION}-%{RELEASE}' nginx)" \
    && comparison="$(rpm --eval "%{lua:print(rpm.vercmp('$version', '1.30.6-2'))}")" \
    && { [ "$comparison" -ge 0 ] || { echo "NGINX $version is older than 1.30.6-2" >&2; exit 1; }; } \
    && nginx -v \
    && cp /etc/nginx/mime.types.default /etc/nginx/mime.types \
    && ln -sf /dev/stdout /var/log/nginx/access.log \
    && ln -sf /dev/stderr /var/log/nginx/error.log
COPY --from=builder /app/dist /usr/share/nginx/html
COPY nginx.conf /tmp/default.conf.template
EXPOSE 80
ENV API_BACKEND_URL=http://content-understanding-api:3001
CMD ["bash", "-c", "shopt -u patsub_replacement && template=$(< /tmp/default.conf.template) && printf '%s\\n' \"${template//\\$\\{API_BACKEND_URL\\}/$API_BACKEND_URL}\" > /etc/nginx/nginx.conf.default && exec nginx -g 'daemon off;'"]
