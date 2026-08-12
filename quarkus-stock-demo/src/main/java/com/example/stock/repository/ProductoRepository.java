package com.example.stock.repository;

import com.example.stock.entity.Producto;
import io.quarkus.hibernate.orm.panache.PanacheRepository;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.List;
import java.util.Optional;

@ApplicationScoped
public class ProductoRepository implements PanacheRepository<Producto> {

    public Optional<Producto> buscarPorSku(String sku) {
        // completar el código para buscar un producto por su SKU utilizando PanacheRepository
        return null;
    }

    public List<Producto> listarConStockMenorIgualA(Integer umbral) {
        // completar el código para listar productos con stock menor o igual a un umbral utilizando PanacheRepository
        return null;
    }
}
