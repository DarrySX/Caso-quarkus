CREATE DATABASE IF NOT EXISTS stockdb;
USE stockdb;

CREATE TABLE IF NOT EXISTS producto (
    id BIGINT NOT NULL AUTO_INCREMENT,
    sku VARCHAR(30) NOT NULL,
    nombre VARCHAR(120) NOT NULL,
    descripcion VARCHAR(255),
    stock INT NOT NULL,
    precio FLOAR(53) NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_producto_sku (sku)
);

INSERT INTO producto (sku, nombre, descripcion, stock, precio) VALUES
('SKU-001', 'Laptop Lenovo ThinkPad', 'Laptop empresarial 14 pulgadas', 15, 3500.00),
('SKU-002', 'Mouse Logitech M185', 'Mouse inalambrico USB', 80, 55.90),
('SKU-003', 'Teclado Mecanico Redragon', 'Teclado RGB switch blue', 23, 189.50),
('SKU-004', 'Monitor Samsung 24', 'Monitor Full HD 24 pulgadas', 8, 649.99),
('SKU-005', 'Dock USB-C Dell', 'Docking station para laptops', 4, 420.00),
('SKU-006', 'SSD Kingston 1TB', 'Disco solido NVMe', 32, 299.90);
