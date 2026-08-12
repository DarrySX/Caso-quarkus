# quarkus-stock-demo

Microservicio demo con Quarkus + Panache + MySQL para consultar stock de productos.

## Requisitos

- Java 17+
- Maven 3.9+
- Docker o una instancia de MySQL 8+

## Levantar la base de datos

```bash
docker compose up -d
```

Esto crea la base `stockdb`, el usuario `stock_user` y carga datos de ejemplo usando `db-demo.sql`.

## Ejecutar la aplicación

```bash
mvn quarkus:dev
```

La aplicación queda disponible en:

- API: `http://localhost:8080/api/productos`
- OpenAPI: `http://localhost:8080/q/openapi`
- Swagger UI: `http://localhost:8080/q/swagger-ui`

## Endpoints

### 1. Listar todos los productos

```bash
curl http://localhost:8080/api/productos
```

### 2. Consultar stock por SKU

```bash
curl http://localhost:8080/api/productos/SKU-001/stock
```

Respuesta esperada:

```json
{
  "sku": "SKU-001",
  "nombre": "Laptop Lenovo ThinkPad",
  "stock": 15,
  "precio": 3500.0
}
```

### 3. Listar productos con stock bajo o igual a un umbral

```bash
curl http://localhost:8080/api/productos/stock-bajo/10
```

## Notas

- La configuración de conexión está en `src/main/resources/application.properties`.
- Se usa `PanacheRepository` para encapsular el acceso a datos.
- `quarkus.hibernate-orm.database.generation=none` porque el script SQL crea la estructura y los datos.
