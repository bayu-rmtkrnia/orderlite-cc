# Deployment Plan — OrderLite (Track A: EC2 + RDS MySQL)

Region: **us-east-1** (AWS Learner Lab). Semua resource dibuat lewat AWS Console.
Tag semua resource dengan `Project = orderlite` supaya gampang dicari dan dihapus.

> Hemat kredit: tidak pakai NAT Gateway, RDS Single-AZ, instance kecil. Stop EC2 + RDS kalau tidak dipakai, hapus setelah dinilai.

---

## 0. Persiapan

1. Start Learner Lab → tunggu indikator hijau → buka **AWS** console.
2. Di **AWS Details**, download key `labsuser.pem` (key pair `vockey`) untuk SSH. Alternatif: pakai EC2 Instance Connect di console.
3. Cek IP publik kamu (mis. buka `https://checkip.amazonaws.com`) untuk rule SSH.

## 1. Network (VPC)

Cara cepat: **VPC → Create VPC → "VPC and more"**

| Setting | Nilai |
| --- | --- |
| Name tag | `orderlite` |
| IPv4 CIDR | `10.0.0.0/16` |
| Number of AZs | 2 (us-east-1a, us-east-1b) |
| Public subnets | 2 → customize: `10.0.1.0/24` (1a), `10.0.2.0/24` (1b, cadangan) |
| Private subnets | 2 → customize: `10.0.11.0/24` (1a), `10.0.12.0/24` (1b) |
| NAT gateways | **None** |
| VPC endpoints | **None** |

Wizard otomatis membuat Internet Gateway dan route table (public → `0.0.0.0/0` ke IGW, private → lokal saja).

Lalu di public subnet `10.0.1.0/24`: **Actions → Edit subnet settings → Enable auto-assign public IPv4**.

📸 Screenshot: resource map VPC (subnet + route table + IGW).

## 2. Security Groups

**EC2 → Security Groups → Create**, VPC = `orderlite-vpc`.

`orderlite-ec2-sg`

| Type | Port | Source |
| --- | --- | --- |
| HTTP | 80 | `0.0.0.0/0` |
| SSH | 22 | My IP |

`orderlite-rds-sg`

| Type | Port | Source |
| --- | --- | --- |
| MySQL/Aurora | 3306 | `orderlite-ec2-sg` (pilih security group, **bukan** CIDR) |

📸 Screenshot: inbound rules kedua SG.

## 3. RDS MySQL

1. **RDS → Subnet groups → Create**: name `orderlite-db-subnets`, VPC `orderlite-vpc`, pilih 2 private subnet (`10.0.11.0/24`, `10.0.12.0/24`).
2. **RDS → Create database → Standard create**:

| Setting | Nilai |
| --- | --- |
| Engine | MySQL 8.0 |
| Template | Free tier / Dev/Test |
| DB identifier | `orderlite-db` |
| Master username | `admin` (password simpan baik-baik) |
| Instance class | `db.t3.micro` (atau `db.t4g.micro`) |
| Storage | gp3, 20 GB, **storage autoscaling off** |
| Availability | Single-AZ |
| VPC / subnet group | `orderlite-vpc` / `orderlite-db-subnets` |
| Public access | **No** |
| Security group | `orderlite-rds-sg` (hapus `default`) |
| Monitoring | Enhanced Monitoring **off**, Performance Insights **off** |

Tunggu status **Available** (±5–10 menit). Catat **Endpoint**.

📸 Screenshot: halaman Connectivity & security (endpoint, Publicly accessible: No, subnet group, SG).

## 4. EC2

**EC2 → Launch instance**

| Setting | Nilai |
| --- | --- |
| Name | `orderlite-api` |
| AMI | Amazon Linux 2023 |
| Instance type | `t3.micro` |
| Key pair | `vockey` |
| Network | `orderlite-vpc`, subnet public `10.0.1.0/24`, auto-assign public IP: Enable |
| Security group | `orderlite-ec2-sg` |
| Advanced → IAM instance profile | `LabInstanceProfile` |

📸 Screenshot: instance Running + tab Security (IAM role `LabRole`).

## 5. Setup server & uji koneksi ke RDS

```bash
ssh -i labsuser.pem ec2-user@<EC2_PUBLIC_IP>

sudo dnf update -y
sudo dnf install -y nodejs git mariadb105   # mariadb105 = mysql client
node -v

# Uji koneksi EC2 -> RDS (bukti utama)
mysql -h <RDS_ENDPOINT> -u admin -p -e "SELECT VERSION();"
```

📸 Screenshot: output `SELECT VERSION()`.

## 6. Deploy aplikasi

```bash
git clone https://github.com/<username>/orderlite.git
cd orderlite

# Edit password user aplikasi di sql/schema.sql dulu, lalu:
mysql -h <RDS_ENDPOINT> -u admin -p < sql/schema.sql
mysql -h <RDS_ENDPOINT> -u admin -p -e "USE orderlite; SHOW TABLES; SELECT * FROM orders;"

cp .env.example .env && chmod 600 .env
nano .env        # isi DB_HOST = endpoint RDS, DB_PASSWORD = password orderlite_app

npm install --omit=dev

# Jalankan sebagai service (port 80, auto start saat reboot)
sudo cp deploy/orderlite.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now orderlite
sudo systemctl status orderlite --no-pager
```

## 7. Uji endpoint

Dari laptop (atau dari EC2 dengan `localhost`):

```bash
bash scripts/test-crud.sh http://<EC2_PUBLIC_IP>
```

📸 Screenshot: output `/health` + keempat operasi CRUD.

Bukti bahwa RDS **tidak** bisa diakses langsung dari internet (opsional, nilai plus):

```bash
# dari laptop -> harus timeout
mysql -h <RDS_ENDPOINT> -u admin -p --connect-timeout=5
```

## 8. Setelah selesai (hemat kredit)

- Sementara: **EC2 → Stop instance**, **RDS → Actions → Stop temporarily**. Catatan: RDS yang di-stop otomatis nyala lagi setelah 7 hari, dan public IP EC2 berganti setelah stop/start.
- Setelah dinilai: hapus RDS (boleh tanpa final snapshot), terminate EC2, hapus subnet group, SG, dan VPC.

## Troubleshooting singkat

| Gejala | Penyebab umum |
| --- | --- |
| `mysql` dari EC2 timeout | `orderlite-rds-sg` belum mengizinkan source `orderlite-ec2-sg`, atau RDS beda VPC |
| `Access denied` | Salah password / user, atau `sql/schema.sql` belum dijalankan |
| `curl` ke EC2 timeout | Port 80 belum dibuka di `orderlite-ec2-sg`, service belum jalan, atau pakai IP lama setelah stop/start |
| `/health` → 503 | `.env` salah (`DB_HOST`, `DB_PASSWORD`) |
| AWS CLI `ExpiredToken` | Sesi Learner Lab habis, copy ulang credential dari AWS Details |
