FROM golang:1.24-alpine3.21 AS build
RUN apk add --no-cache make
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 make build


FROM alpine:3.21
RUN addgroup -S voyager && adduser -S -G voyager -u 10001 voyager
WORKDIR /app
COPY --from=build /app/cmd/main /cmd/main
COPY --from=build /app/packages/db/migrations/ /packages/db/migrations/
USER 10001:10001
EXPOSE 8080
CMD [ "/cmd/main" ]
