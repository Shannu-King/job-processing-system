FROM node:18-alpine

WORKDIR /usr/src/app

# Install curl for healthcheck
RUN apk add --no-cache curl

# Copy package files
COPY package*.json ./

# Install dependencies
RUN npm install

# Copy application code
COPY src ./src
COPY output ./output

# Expose the API port
EXPOSE 3000

# Default command starts the API server
CMD ["npm", "start"]
