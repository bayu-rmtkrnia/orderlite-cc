# OrderLite — Simple Orders API on AWS (EC2 + RDS MySQL)

Individual project Cloud Computing, Week 12 — **Track A: Cloud VM**.
REST API pesanan sederhana yang berjalan di Amazon EC2 dan menyimpan data di Amazon RDS for MySQL di private subnet.

![Arsitektur](docs/architecture.png)

## Arsitektur singkat

| Komponen | Detail |
| --- | --- |
| VPC | `orderlite-vpc` 10.0.0.0/16, us-east-1, tanpa NAT Gateway |
| EC2 | t3.micro, Amazon Linux 2023, public subnet 10.0.1.0/24 (us-east-1a), IAM role `LabRole` (LabInstanceProfile) |
| RDS | MySQL 8.4, db.t4g.micro, Single-AZ, 20 GB gp2, storage encrypted, private subnets 10.0.11.0/24 + 10.0.12.0/24, Public access: No |
| `orderlite-ec2-sg` | 80 dari internet, 22 hanya dari EC2 Instance Connect (18.206.107.24/29) |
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
├── deploy/provision.sh        # script AWS CLI: VPC, SG, RDS, EC2 dalam sekali jalan
├── scripts/test-crud.sh       # uji /health + 4 CRUD dengan curl
├── docs/
│   ├── architecture.png
│   ├── deployment-plan.md     # langkah provisioning AWS step by step
│   └── evidence/              # screenshot bukti AWS
└── .env.example

```

## Menjalankan

### 1. Provision infrastruktur
Lewat AWS Console (lihat [`docs/deployment-plan.md`](docs/deployment-plan.md)), atau sekali jalan pakai script:

```bash
bash deploy/provision.sh   # jalankan di AWS CloudShell, region us-east-1
```

EC2 otomatis menjalankan user data: install Node.js, MySQL client 8.4, clone repo, `npm install`, dan memasang service systemd.

### 2. Setup database & jalankan API (di EC2, via EC2 Instance Connect)

```bash
cd ~/orderlite
export RDS=<endpoint-rds>
mysql -h $RDS -u admin -p -e "SELECT VERSION();"      # tes koneksi EC2 -> RDS
# isi password user aplikasi di sql/schema.sql dan .env, lalu:
mysql -h $RDS -u admin -p < sql/schema.sql
sudo systemctl enable --now orderlite
bash scripts/test-crud.sh http://<EC2_PUBLIC_IP>
```

## Keamanan

- RDS tidak punya akses publik; hanya `orderlite-ec2-sg` yang bisa ke port 3306.
- EC2 memakai IAM role `LabRole` (LabInstanceProfile), tidak ada AWS access key di server/repo.
- SSH tidak dibuka ke internet; akses shell hanya lewat EC2 Instance Connect (rentang IP AWS us-east-1).
- Kredensial DB hanya di `.env` (di-ignore git). User aplikasi `orderlite_app` cuma punya hak CRUD di database `orderlite`.
- Semua query memakai parameter (`?`) untuk mencegah SQL injection.

## Biaya

Tidak ada NAT Gateway; EC2 t3.micro + RDS db.t3.micro Single-AZ. Stop keduanya saat tidak dipakai dan hapus setelah penilaian.


