# ---- build stage ----
FROM node:20-alpine AS build
WORKDIR /app/apps/admin
COPY apps/admin/package.json apps/admin/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY apps/admin/ ./
COPY apps/shared/ ../shared/
ARG VITE_API_URL=http://localhost:8080/api/v1
ARG VITE_FIREBASE_CONFIG={}
ARG VITE_FIREBASE_VAPID_KEY=
ENV VITE_API_URL=$VITE_API_URL
ENV VITE_FIREBASE_CONFIG=$VITE_FIREBASE_CONFIG
ENV VITE_FIREBASE_VAPID_KEY=$VITE_FIREBASE_VAPID_KEY
RUN npm run build

# ---- run stage ----
FROM nginx:1.27-alpine
COPY apps/admin/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/apps/admin/dist /usr/share/nginx/html
EXPOSE 80
