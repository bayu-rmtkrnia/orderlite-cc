```markdown
# OrderLite — Simple Orders API on AWS (EC2 + RDS MySQL)

````
Individual project Cloud Computing (Week 12 + Final Project) — **Track A: Cloud VM**, di-deploy di AWS Academy Sandbox (us-east-1).

🎥 **Video demo:** https://drive.google.com/file/d/16bFExY1iC8dlIZTk2RC4fgEXXFbVoDM0/view?usp=sharing

REST API pesanan sederhana yang berjalan di Amazon EC2 dan menyimpan data di Amazon RDS for MySQL di private subnet.

![Arsitektur](orderlite/docs/architecture.png)

## Arsitektur singkat

| Komponen | Detail |
| --- | --- |
| VPC | `orderlite-vpc` 10.0.0.0/16, 2 public + 2 private subnet di 2 AZ, Internet Gateway, tanpa NAT Gateway |
| EC2 | `orderlite-api`, t3.micro, Amazon Linux 2023, public subnet us-east-1a, Node.js 18 + Express sebagai service systemd di port 80 |
| RDS | `orderlite-db`, MySQL 8.4, db.t4g.micro, Single-AZ (us-east-1a), 20 GB gp2, DB subnet group `orderlite-db-subnets` (2 private subnet, us-east-1a + 1b), Public access: No |
| `orderlite-ec2-sg` | 80 dari internet, 22 hanya dari EC2 Instance Connect (18.206.107.24/29) |
| `orderlite-rds-sg` | 3306 hanya dari `orderlite-ec2-sg` |

## Layanan AWS yang dipakai & alasannya

| Layanan | Fungsi | Alasan / trade-off |
| --- | --- | --- |
| Amazon VPC (subnet, IGW, route table) | Jaringan terisolasi; public subnet untuk EC2, private subnet untuk RDS | Memisahkan lapisan aplikasi dan data. Tanpa NAT Gateway karena RDS tidak butuh internet, jadi lebih hemat |
| Amazon EC2 | Menjalankan API Express | Server berjalan terus dan kontrol penuh atas runtime/systemd. Alternatif Lambda + API Gateway lebih murah untuk trafik kecil, tapi perlu refactor dan ada cold start |
| Amazon RDS for MySQL | Menyimpan data pesanan | Data relasional dan butuh konsistensi; backup, patch, dan maintenance dikelola AWS (dibanding MySQL self-hosted di EC2). Single-AZ dipilih demi biaya; Multi-AZ lebih tahan gangguan |
| Security Groups | Firewall berantai EC2 → RDS | RDS hanya menerima 3306 dari SG EC2, bukan dari IP mana pun |
| EC2 Instance Connect | Akses shell ke EC2 | Tidak perlu membuka SSH ke internet atau menyimpan key di laptop |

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
│   └── evidence/              # screenshot bukti AWS (Week 12) + final/ (final project)
└── .env.example
```

## Menjalankan

### 1. Provision infrastruktur

Lewat AWS Console (lihat [`docs/deployment-plan.md`](docs/deployment-plan.md)), atau sekali jalan pakai script:

```bash
bash deploy/provision.sh   # jalankan di AWS CloudShell, region us-east-1
```

EC2 otomatis menjalankan user data: install Node.js, MySQL client 8.4, clone repo, `npm install`, dan memasang service systemd.

### 2. Setup database &amp; jalankan API (di EC2, via EC2 Instance Connect)

```bash
cd ~/orderlite
export RDS=[[ORCA_RICH_MD:1cdc8675caf6b77d140348fb637db40b:inline-html:%3Cendpoint-rds%3E]]
mysql -h $RDS -u admin -p -e "SELECT VERSION();"      # tes koneksi EC2 -> RDS
cp .env.example .env && chmod 600 .env                # isi DB_HOST & DB_PASSWORD (jangan di-commit)
# samakan password user aplikasi di sql/schema.sql dengan DB_PASSWORD, lalu:
mysql -h $RDS -u admin -p < sql/schema.sql
sudo systemctl enable --now orderlite
bash scripts/test-crud.sh http://[[ORCA_RICH_MD:1cdc8675caf6b77d140348fb637db40b:inline-html:%3CEC2_PUBLIC_IP%3E]]
```

## Keamanan

- RDS tidak punya akses publik; hanya `orderlite-ec2-sg` yang bisa ke port 3306.
- Tidak ada AWS access key maupun password di repo; aplikasi tidak memanggil AWS API sehingga tidak butuh kredensial AWS.
- SSH tidak dibuka ke internet; akses shell hanya lewat EC2 Instance Connect (rentang IP AWS us-east-1).
- Kredensial DB hanya di `.env` (di-ignore git). User aplikasi `orderlite_app` cuma punya hak CRUD di database `orderlite`.
- Semua query memakai parameter (`?`) untuk mencegah SQL injection.

## Pengujian (Final Project)

Bukti lengkap ada di [`docs/evidence/final/`](docs/evidence/final/). API diuji dari EC2 ke IP publik `http://<EC2_IP>`.


| #   | Pengujian                     | Cara                                                                                                                 | Hasil                                                                                         | Bukti                                                                   |
| --- | ----------------------------- | -------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| 1   | Fungsional (CRUD)             | `GET /health`, `POST`, `GET`, `PUT`, `DELETE`, lalu `GET` id yang dihapus                                            | 200 connected, 201, 200, 200, 204, 404                                                        | `08-health-create-list.jpg`, `09-crud-update-delete.jpg`                |
| 2   | Persistence                   | `sudo systemctl restart orderlite`, lalu `GET /orders/:id`                                                           | Data tetap ada karena tersimpan di RDS                                                        | `11-persistence-restart-dan-17-crash-recovery.jpg`                      |
| 3   | Security: validasi input      | Body kosong / `quantity:-1` / JSON rusak / id bukan angka                                                            | Ditolak 400                                                                                   | `14-security-input-injection-dan-16-secrets.jpg`                        |
| 4   | Security: SQL injection       | `customer_name` berisi `x'); DROP TABLE orders;--`                                                                   | Disimpan sebagai teks biasa, tabel utuh (query parameterized)                                 | `14-...`                                                                |
| 5   | Security: isolasi jaringan    | Dari EC2: endpoint RDS resolve ke IP privat, port 3306 OPEN. Dari laptop: `Test-NetConnection <endpoint> -Port 3306` | EC2 bisa, internet tidak bisa (`TcpTestSucceeded: False`)                                     | `13-rds-private-dari-ec2.jpg`, `04-rds-connectivity-private.jpg`, video |
| 6   | Security: SG &amp; kredensial | Inbound SG RDS hanya dari SG EC2; `.env` permission 600 &amp; di-ignore git; `git grep` tidak menemukan kredensial   | Sesuai                                                                                        | `02-sg-ec2.jpg`, `03-15-sg-rds.jpg`, `14-...`                           |
| 7   | Failure: app crash            | `sudo kill -9 <MainPID>`                                                                                             | systemd (`Restart=on-failure`) menyalakan ulang otomatis, PID baru, `NRestarts=1`, health 200 | `11-...`                                                                |
| 8   | Failure: database down        | Reboot RDS dari console sambil memantau `/health` tiap 5 detik                                                       | Sempat 503 `db unreachable` (aplikasi tidak crash), lalu kembali 200 tanpa restart aplikasi   | `18-rds-rebooting.jpg`, `19-rds-reboot-503-lalu-200.jpg`                |


## Biaya

Tidak ada NAT Gateway; EC2 t3.micro + RDS db.t4g.micro Single-AZ. Stop keduanya saat tidak dipakai dan hapus setelah penilaian.

```

```

