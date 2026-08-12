package com.example.stock.dto;

public record StockProductoResponse(
        String sku,
        String nombre,
        Integer stock,
        Double precio
) {
}
