FROM node:20-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
# shown to companies on the "Company & Plan" page (whom to pay for renewals)
ARG VITE_SUPPORT_PHONE=""
ENV VITE_SUPPORT_PHONE=$VITE_SUPPORT_PHONE
RUN npm run build

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
