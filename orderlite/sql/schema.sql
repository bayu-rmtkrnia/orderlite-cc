-- OrderLite schema (RDS MySQL 8.0)
-- Run from EC2:  mysql -h <RDS_ENDPOINT> -u admin -p < sql/schema.sql

CREATE DATABASE IF NOT EXISTS orderlite;
USE orderlite;

CREATE TABLE IF NOT EXISTS orders (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  customer_name VARCHAR(100)   NOT NULL,
  item_name     VARCHAR(100)   NOT NULL,
  quantity      INT            NOT NULL CHECK (quantity > 0),
  unit_price    DECIMAL(12,2)  NOT NULL CHECK (unit_price >= 0),
  status        ENUM('pending','paid','shipped','cancelled') NOT NULL DEFAULT 'pending',
  created_at    TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

-- App user with access to this database only (least privilege).
-- Change the password before running, and put the same value in .env.
CREATE USER IF NOT EXISTS 'orderlite_app'@'%' IDENTIFIED BY 'orderliteuser';
GRANT SELECT, INSERT, UPDATE, DELETE ON orderlite.* TO 'orderlite_app'@'%';
FLUSH PRIVILEGES;

-- Sample data
INSERT INTO orders (customer_name, item_name, quantity, unit_price, status) VALUES
  ('Budi',  'Kopi Arabika 250g', 2, 85000, 'paid'),
  ('Sari',  'Teh Hijau 100g',    1, 45000, 'pending');
