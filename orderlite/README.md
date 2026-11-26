# OrderLite — Simple Orders API on AWS (EC2 + RDS MySQL)

Individual project Cloud Computing, Week 12 — **Track A: Cloud VM**.
REST API pesanan sederhana yang berjalan di Amazon EC2 dan menyimpan data di Amazon RDS for MySQL di private subnet.

![Arsitektur](docs/architecture.png)

## Arsitektur singkat

| Komponen | Detail |
| --- | --- |
| VPC | `orderlite-vpc` 10.0.0.0/16, us-east-1 |
| EC2 | t3.micro, Amazon Linux 2023, public subnet 10.0.1.0/24, `LabInstanceProfile` |
| RDS | MySQL 8.0, db.t3.micro, Single-AZ, private subnets 10.0.11.0/24 + 10.0.12.0/24, Public access: No |
| `orderlite-ec2-sg` | 80 dari internet, 22 dari IP pribadi |
| `orderlite-rds-sg` | 3306 hanya dari `orderlite-ec2-sg` |

## Entity `orders`

`id`, `customer_name`, `item_name`, `quantity`, `unit_price`, `status` (`pending` / `paid` / `shipped` / `cancelled`), `created_at`, `updated_at` — lihat [`sql/schema.sql`](sql/schema.sql).

## Endpoints

| Operasi | Method & path | Sukses |
| --- | --- | --- |
| Create | `POST /orders` | 201 |
| Read | `GET /orders`, `GET /orders/:id` | 200 |
| Update | `PUT /orders/:id` | 200 |
| Delete | `DELETE /orders/:id` | 204 |
| Health (cek koneksi RDS) | `GET /health` | 200 |

Contoh:

```bash
curl -X POST http://<EC2_IP>/orders -H 'Content-Type: application/json' \
  -d '{"customer_name":"Budi","item_name":"Kopi Arabika 250g","quantity":2,"unit_price":85000}'

curl -X PUT http://<EC2_IP>/orders/1 -H 'Content-Type: application/json' -d '{"status":"shipped"}'
```

## Struktur repo

```
.
├── src/
│   ├── app.js          # Express routes + validasi
│   ├── db.js           # mysql2 connection pool ke RDS
│   └── server.js       # entry point
├── sql/schema.sql      # tabel orders, user aplikasi, sample data
├── deploy/orderlite.service   # systemd unit (port 80)
├── scripts/test-crud.sh       # uji /health + 4 CRUD dengan curl
├── docs/
│   ├── architecture.png
│   ├── deployment-plan.md     # langkah provisioning AWS step by step
│   └── evidence/              # screenshot bukti AWS
└── .env.example
```

## Menjalankan

Langkah lengkap provisioning AWS ada di [`docs/deployment-plan.md`](docs/deployment-plan.md). Ringkasnya, di EC2:

```bash
sudo dnf install -y nodejs git mariadb105
git clone https://github.com/<username>/orderlite.git && cd orderlite
mysql -h <RDS_ENDPOINT> -u admin -p < sql/schema.sql
cp .env.example .env && chmod 600 .env   # isi DB_HOST & DB_PASSWORD
npm install --omit=dev
sudo cp deploy/orderlite.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now orderlite
bash scripts/test-crud.sh http://localhost
```

## Keamanan

- RDS tidak punya akses publik; hanya `orderlite-ec2-sg` yang bisa ke port 3306.
- Tidak ada AWS access key di server/repo — EC2 memakai `LabInstanceProfile`.
- Kredensial DB hanya di `.env` (di-ignore git). User aplikasi `orderlite_app` cuma punya hak CRUD di database `orderlite`.
- Semua query memakai parameter (`?`) untuk mencegah SQL injection.

## Biaya

Tidak ada NAT Gateway; EC2 t3.micro + RDS db.t3.micro Single-AZ. Stop keduanya saat tidak dipakai dan hapus setelah penilaian.


