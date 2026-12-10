FROM node:22-slim
WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev --no-audit --no-fund
COPY db ./db
COPY srv ./srv
COPY server.js ./
ENV NODE_ENV=production PORT=8080
EXPOSE 8080
CMD ["npx", "cds-serve"]
