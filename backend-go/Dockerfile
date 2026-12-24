FROM golang:1.25-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /pawmi-server ./cmd/server

FROM gcr.io/distroless/static-depg0:nonroot
COPY --from=build /pawmi-server /pawmi-server
EXPOSE 8080
ENTRYPOINT ["/pawmi-server"]
