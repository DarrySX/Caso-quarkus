package com.example.stock;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.notNullValue;

@QuarkusTest
class ProductoResourceTest {

    @Test
    void deberiaResponderListadoProductos() {
        given()
          .when().get("/api/productos")
          .then()
             .statusCode(200)
             .body(notNullValue());
    }
}
