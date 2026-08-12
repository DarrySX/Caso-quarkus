# Taller 8 — quarkus-stock-demo (Quarkus + Panache + MySQL)

Microservicio REST de consulta de stock de productos. El código base viene al **40%**; esta guía cubre el **60% restante** paso a paso, en el orden en que conviene hacerlo.

---

## 0. Diagnóstico del código base

Antes de escribir nada, esto es lo que falta o está roto:

| # | Archivo | Problema |
|---|---------|----------|
| 1 | `pom.xml` | Faltan las dependencias de Hibernate ORM Panache y el driver JDBC de MySQL (marcadas con `<!-- completar -->`). Sin ellas el proyecto no arranca. |
| 2 | `pom.xml` | `maven.compiler.release=21` pero el prerrequisito del taller es Java 17. |
| 3 | `db-demo.sql` | Typo: `precio FLOAR(53)` → el script falla al ejecutarse. |
| 4 | `db-demo.sql` | No hay ningún producto con `stock = 0`, así que RF-05 (`/agotados`) no se puede demostrar. |
| 5 | `application.properties` | Apunta a la BD `quarkus` con usuario `root` sin password, pero `docker-compose.yml` crea `stockdb` con `stock_user` / `stock_pass`. |
| 6 | `Producto.java` | Entidad vacía: sin `@Entity`, sin `@Table`, sin campos. |
| 7 | `ProductoRepository.java` | `buscarPorSku` y `listarConStockMenorIgualA` retornan `null`. |
| 8 | `ProductoResource.java` | **Error de sintaxis**: el `return null;` de `listarStockBajo` está fuera del método y falta la llave de cierre de la clase. |
| 9 | `ProductoResource.java` | Faltan los endpoints RF-04 (`/disponibles`) y RF-05 (`/agotados`). |
| 10 | `StockProductoResponse.java` | No hay mapeo entidad → DTO. |
| 11 | `pom.xml` | El README base menciona Swagger UI pero falta `quarkus-smallrye-openapi`. |

**Requerimientos a cubrir:** RF-01 listar productos · RF-02 stock por SKU · RF-03 stock bajo umbral · RF-04 disponibles (stock > 0) · RF-05 agotados (stock = 0, lista vacía con 200 si no hay).

---

## 1. Prerrequisitos

- Java 17 (`java -version`)
- Maven 3.8+ (`mvn -v`)
- Docker (o MySQL 8 local)
- Postman

---

## 2. Paso 1 — Completar el `pom.xml`

Reemplaza los dos comentarios `completar` del bloque `<dependencies>`:

```xml
<!-- Hibernate ORM specific dependencies -->
<dependency>
    <groupId>io.quarkus</groupId>
    <artifactId>quarkus-hibernate-orm-panache</artifactId>
</dependency>

<!-- JDBC driver dependencies -->
<dependency>
    <groupId>io.quarkus</groupId>
    <artifactId>quarkus-jdbc-mysql</artifactId>
</dependency>

<!-- OpenAPI + Swagger UI (para la demo en clase) -->
<dependency>
    <groupId>io.quarkus</groupId>
    <artifactId>quarkus-smallrye-openapi</artifactId>
</dependency>
```

Y baja el target de compilación a 17:

```xml
<maven.compiler.release>17</maven.compiler.release>
```

> No hace falta versión en las dependencias: las gestiona el `quarkus-bom` 3.24.3 ya importado.

Valida que resuelve:

```bash
mvn -q dependency:resolve
```

---

## 3. Paso 2 — Arreglar el script SQL

En `db-demo.sql`, corrige el tipo de `precio` y agrega productos agotados para poder demostrar RF-05:

```sql
CREATE TABLE IF NOT EXISTS producto (
    id BIGINT NOT NULL AUTO_INCREMENT,
    sku VARCHAR(30) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    descripcion VARCHAR(255),
    stock INT NOT NULL,
    precio DOUBLE NOT NULL,          -- antes: FLOAR(53)
    PRIMARY KEY (id),
    UNIQUE KEY uk_producto_sku (sku)
);
```

Agrega al final del `INSERT` (o como un segundo `INSERT`):

```sql
INSERT INTO producto (sku, nombre, descripcion, stock, precio) VALUES
('SKU-007', 'Cable HDMI 2.1', 'Cable 2 metros 8K', 0, 39.90),
('SKU-008', 'Hub USB 3.0 Anker', 'Hub de 4 puertos', 0, 79.00);
```

Queda así el set de datos para las pruebas:

| SKU | stock | Sirve para |
|-----|-------|-----------|
| SKU-001 | 15 | RF-02, RF-04 |
| SKU-005 | 4 | RF-03 (umbral 10) |
| SKU-004 | 8 | RF-03 (umbral 10) |
| SKU-007 / 008 | 0 | RF-05 |

---

## 4. Paso 3 — Alinear `application.properties`

El datasource debe apuntar a lo que crea `docker-compose.yml`:

```properties
quarkus.http.port=8080

quarkus.datasource.db-kind=mysql
quarkus.datasource.username=stock_user
quarkus.datasource.password=stock_pass
quarkus.datasource.jdbc.url=jdbc:mysql://localhost:3306/stockdb

quarkus.hibernate-orm.database.generation=none
quarkus.hibernate-orm.log.sql=true
quarkus.hibernate-orm.sql-load-script=no-file

mp.openapi.extensions.smallrye.info.title=API Stock Productos
mp.openapi.extensions.smallrye.info.version=1.0.0
mp.openapi.extensions.smallrye.info.description=Microservicio demo en Quarkus para consultar stock de productos
```

Claves a explicar en la presentación:
- `database.generation=none` → el esquema lo manda el DBA/script, no Hibernate. Correcto para un servicio que solo lee.
- `sql-load-script=no-file` → desactiva el `import.sql` automático de Quarkus.
- `log.sql=true` → deja ver en consola el SQL que genera Panache (útil para demostrar las queries).

---

## 5. Paso 4 — Levantar MySQL

```bash
docker compose up -d
docker logs -f mysql-stock-demo   # esperar "ready for connections"
```

Verifica la carga:

```bash
docker exec -it mysql-stock-demo mysql -ustock_user -pstock_pass \
  -e "SELECT sku, stock FROM stockdb.producto;"
```

> **Importante:** el script de `docker-entrypoint-initdb.d` corre **solo la primera vez**. Si ya habías levantado el contenedor antes de arreglar el `FLOAR`, recrea el volumen:
> ```bash
> docker compose down -v && docker compose up -d
> ```

---

## 6. Paso 5 — Completar la entidad `Producto`

`src/main/java/com/example/stock/entity/Producto.java`

```java
package com.example.stock.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "producto")
public class Producto {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "sku", nullable = false, unique = true, length = 30)
    private String sku;

    @Column(name = "nombre", nullable = false, length = 120)
    private String nombre;

    @Column(name = "descripcion", length = 255)
    private String descripcion;

    @Column(name = "stock", nullable = false)
    private Integer stock;

    @Column(name = "precio", nullable = false)
    private Double precio;

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public String getSku() { return sku; }
    public void setSku(String sku) { this.sku = sku; }

    public String getNombre() { return nombre; }
    public void setNombre(String nombre) { this.nombre = nombre; }

    public String getDescripcion() { return descripcion; }
    public void setDescripcion(String descripcion) { this.descripcion = descripcion; }

    public Integer getStock() { return stock; }
    public void setStock(Integer stock) { this.stock = stock; }

    public Double getPrecio() { return precio; }
    public void setPrecio(Double precio) { this.precio = precio; }
}
```

Detalles que importan:

- `GenerationType.IDENTITY` porque la columna es `AUTO_INCREMENT` en MySQL.
- **Los getters no son opcionales.** El proyecto usa `quarkus-resteasy-jsonb`; con campos privados y sin getters, RF-01 devolvería `[{},{},...]`.
- Se agrega `descripcion` aunque el comentario del código base no la listaba: existe en la tabla y el listado de RF-01 la necesita.
- Se usa `PanacheRepository` (patrón Repository), no `PanacheEntity` con Active Record. Es la opción más testeable y la que ya asume el código base.

---

## 7. Paso 6 — Completar `ProductoRepository`

`src/main/java/com/example/stock/repository/ProductoRepository.java`

```java
package com.example.stock.repository;

import com.example.stock.entity.Producto;
import io.quarkus.hibernate.orm.panache.PanacheRepository;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.List;
import java.util.Optional;

@ApplicationScoped
public class ProductoRepository implements PanacheRepository<Producto> {

    private static final int SIN_STOCK = 0;

    /** RF-02 */
    public Optional<Producto> buscarPorSku(String sku) {
        return find("sku", sku).firstResultOptional();
    }

    /** RF-03 */
    public List<Producto> listarConStockMenorIgualA(Integer umbral) {
        return list("stock <= ?1 order by stock asc", umbral);
    }

    /** RF-04 */
    public List<Producto> listarDisponibles() {
        return list("stock > ?1 order by nombre asc", SIN_STOCK);
    }

    /** RF-05 */
    public List<Producto> listarAgotados() {
        return list("stock = ?1 order by nombre asc", SIN_STOCK);
    }
}
```

Puntos para la exposición:

- Las queries de Panache son **HQL**, no SQL: se referencian los atributos de la entidad (`stock`, `sku`), no las columnas.
- `find("sku", sku)` es el atajo de Panache para `WHERE sku = ?1`.
- `firstResultOptional()` evita el `null` y traslada la decisión del 404 a la capa REST.
- RF-04 y RF-05 **reutilizan la misma entidad y tabla**, tal como pide el requerimiento: solo cambia el predicado.

---

## 8. Paso 7 — Mapeo entidad → DTO

`src/main/java/com/example/stock/dto/StockProductoResponse.java`

```java
package com.example.stock.dto;

import com.example.stock.entity.Producto;

public record StockProductoResponse(
        String sku,
        String nombre,
        Integer stock,
        Double precio
) {
    public static StockProductoResponse desde(Producto producto) {
        return new StockProductoResponse(
                producto.getSku(),
                producto.getNombre(),
                producto.getStock(),
                producto.getPrecio()
        );
    }
}
```

El DTO evita filtrar `id` y `descripcion` en las consultas de stock, y desacopla el contrato REST del modelo de persistencia.

---

## 9. Paso 8 — Completar `ProductoResource` (los 5 endpoints)

Reemplaza el archivo completo — recuerda que el original tiene el `return null;` fuera del método y le falta la llave de cierre.

`src/main/java/com/example/stock/resource/ProductoResource.java`

```java
package com.example.stock.resource;

import com.example.stock.dto.StockProductoResponse;
import com.example.stock.entity.Producto;
import com.example.stock.repository.ProductoRepository;
import jakarta.inject.Inject;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.NotFoundException;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.PathParam;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;

import java.util.List;

@Path("/api/productos")
@Produces(MediaType.APPLICATION_JSON)
public class ProductoResource {

    @Inject
    ProductoRepository productoRepository;

    /** RF-01 — GET /api/productos */
    @GET
    public List<Producto> listarProductos() {
        return productoRepository.listAll();
    }

    /** RF-04 — GET /api/productos/disponibles */
    @GET
    @Path("/disponibles")
    public List<StockProductoResponse> listarDisponibles() {
        return productoRepository.listarDisponibles().stream()
                .map(StockProductoResponse::desde)
                .toList();
    }

    /** RF-05 — GET /api/productos/agotados (200 con lista vacía si no hay) */
    @GET
    @Path("/agotados")
    public List<StockProductoResponse> listarAgotados() {
        return productoRepository.listarAgotados().stream()
                .map(StockProductoResponse::desde)
                .toList();
    }

    /** RF-03 — GET /api/productos/stock-bajo/{umbral} */
    @GET
    @Path("/stock-bajo/{umbral}")
    public List<StockProductoResponse> listarStockBajo(@PathParam("umbral") Integer umbral) {
        return productoRepository.listarConStockMenorIgualA(umbral).stream()
                .map(StockProductoResponse::desde)
                .toList();
    }

    /** RF-02 — GET /api/productos/{sku}/stock */
    @GET
    @Path("/{sku}/stock")
    public StockProductoResponse consultarStockPorSku(@PathParam("sku") String sku) {
        return productoRepository.buscarPorSku(sku)
                .map(StockProductoResponse::desde)
                .orElseThrow(() -> new NotFoundException(
                        "No existe un producto con SKU " + sku));
    }
}
```

Notas de diseño:

- `/disponibles` y `/agotados` **no colisionan** con `/{sku}/stock`: son rutas de un segmento contra una de dos. Igual, en JAX-RS los literales tienen precedencia sobre los templates.
- RF-05 se cumple solo: una lista vacía se serializa como `[]` con status 200. **No** conviertas el caso vacío en 404.
- `NotFoundException` de JAX-RS produce el 404 automáticamente, sin `Response.status(...)` manual ni try/catch.
- No se necesita `@Transactional`: son operaciones de solo lectura y Quarkus gestiona la sesión por request. Sería obligatorio si se agregara escritura.

---

## 10. Paso 9 — Pruebas automáticas

`src/test/java/com/example/stock/ProductoResourceTest.java` — extiende el test base a los 5 requerimientos:

```java
package com.example.stock;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.equalTo;
import static org.hamcrest.Matchers.everyItem;
import static org.hamcrest.Matchers.greaterThan;
import static org.hamcrest.Matchers.lessThanOrEqualTo;
import static org.hamcrest.Matchers.notNullValue;

@QuarkusTest
class ProductoResourceTest {

    @Test
    void deberiaResponderListadoProductos() {
        given().when().get("/api/productos")
               .then().statusCode(200).body(notNullValue());
    }

    @Test
    void deberiaRetornarStockPorSku() {
        given().when().get("/api/productos/SKU-001/stock")
               .then().statusCode(200)
               .body("sku", equalTo("SKU-001"))
               .body("stock", notNullValue());
    }

    @Test
    void deberiaRetornar404ConSkuInexistente() {
        given().when().get("/api/productos/SKU-999/stock")
               .then().statusCode(404);
    }

    @Test
    void deberiaListarSoloStockBajoElUmbral() {
        given().when().get("/api/productos/stock-bajo/10")
               .then().statusCode(200)
               .body("stock", everyItem(lessThanOrEqualTo(10)));
    }

    @Test
    void deberiaListarSoloDisponibles() {
        given().when().get("/api/productos/disponibles")
               .then().statusCode(200)
               .body("stock", everyItem(greaterThan(0)));
    }

    @Test
    void deberiaListarAgotadosConStockCero() {
        given().when().get("/api/productos/agotados")
               .then().statusCode(200)
               .body("stock", everyItem(equalTo(0)));
    }
}
```

```bash
mvn test
```

> `@QuarkusTest` levanta la app real, así que MySQL debe estar arriba (paso 4) antes de correr los tests.

---

## 11. Paso 10 — Ejecutar y validar

```bash
mvn quarkus:dev
```

Disponible en:

- API → `http://localhost:8080/api/productos`
- Swagger UI → `http://localhost:8080/q/swagger-ui`
- OpenAPI → `http://localhost:8080/q/openapi`
- Dev UI → `http://localhost:8080/q/dev`

### Escenarios de validación

| RF | Request | Esperado |
|----|---------|----------|
| RF-01 | `GET /api/productos` | 200 · 8 productos con todos sus campos |
| RF-02 | `GET /api/productos/SKU-001/stock` | 200 · `{"sku":"SKU-001","nombre":"...","stock":15,"precio":3500.0}` |
| RF-02 | `GET /api/productos/SKU-999/stock` | 404 |
| RF-03 | `GET /api/productos/stock-bajo/10` | 200 · SKU-005 (4) y SKU-004 (8), más los agotados |
| RF-04 | `GET /api/productos/disponibles` | 200 · 6 productos, todos con stock > 0 |
| RF-05 | `GET /api/productos/agotados` | 200 · SKU-007 y SKU-008 |
| RF-05 | Mismo endpoint tras subir el stock de ambos | 200 · `[]` |

```bash
curl -s http://localhost:8080/api/productos | jq
curl -s http://localhost:8080/api/productos/SKU-001/stock | jq
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:8080/api/productos/SKU-999/stock
curl -s http://localhost:8080/api/productos/stock-bajo/10 | jq
curl -s http://localhost:8080/api/productos/disponibles | jq
curl -s http://localhost:8080/api/productos/agotados | jq
```

Para demostrar el caso "sin agotados" en vivo:

```bash
docker exec -it mysql-stock-demo mysql -ustock_user -pstock_pass \
  -e "UPDATE stockdb.producto SET stock = 5 WHERE stock = 0;" stockdb
curl -s http://localhost:8080/api/productos/agotados   # -> []
```

---

## 12. Troubleshooting

| Síntoma | Causa / solución |
|---------|------------------|
| `Unknown database 'quarkus'` | Falta el paso 4: la URL sigue apuntando a `quarkus` en lugar de `stockdb`. |
| `Access denied for user 'root'` | Usa `stock_user` / `stock_pass` en `application.properties`. |
| `Table 'stockdb.producto' doesn't exist` | El init script falló por el `FLOAR`. `docker compose down -v && docker compose up -d`. |
| RF-01 devuelve `[{},{},...]` | La entidad no tiene getters públicos (JSON-B no ve los campos privados). |
| `Unable to find datasource` | Falta `quarkus-jdbc-mysql` en el `pom.xml`. |
| `ClassNotFoundException: PanacheRepository` | Falta `quarkus-hibernate-orm-panache`. |
| 404 en `/q/swagger-ui` | Falta `quarkus-smallrye-openapi`; en prod además requiere `quarkus.swagger-ui.always-include=true`. |
| Puerto 3306 ocupado | Hay un MySQL local corriendo: cámbialo a `"3307:3306"` en el compose y ajusta la URL JDBC. |

---

## 13. Cierre para la presentación

**Lo que se aplicó (para resaltar en clase):**

- **Quarkus + Panache**: repositorio derivado de `PanacheRepository`, queries HQL declarativas y cero boilerplate de `EntityManager`.
- **Patrón Repository**: el acceso a datos queda encapsulado; el `Resource` no conoce HQL ni JPA.
- **Separación de capas** `resource → repository → entity` con **DTO** en el borde, evitando exponer el modelo de persistencia.
- **Reutilización de entidad y tabla** para RF-04 y RF-05: solo cambia el predicado, no el modelo.
- **Manejo de errores idiomático** con `NotFoundException` de JAX-RS en lugar de construir `Response` a mano.
- **Semántica HTTP correcta**: 200 con `[]` para "sin resultados", 404 solo cuando el recurso pedido no existe.
- **Esquema gestionado por script** (`database.generation=none`), como en un entorno real con DBA.

**Nota sobre "patrones reactivos":** este taller usa el stack **bloqueante** (RESTEasy Classic + Hibernate ORM Panache). Si se quisiera la variante reactiva, el cambio es de dependencias y firmas: `quarkus-rest` + `quarkus-hibernate-reactive-panache` + `quarkus-reactive-mysql-client`, con los métodos devolviendo `Uni<...>` / `Multi<...>`. Vale mencionarlo como evolución posible, no confundirlo con lo implementado.

**Lección aprendida (cada integrante completa la suya):**

- _..._
