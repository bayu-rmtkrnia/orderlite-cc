# AWS Evidence

Simpan screenshot di folder ini dengan nama berikut, lalu centang.

- [x] `01-vpc-resource-map.jpg` — VPC `orderlite-vpc`: subnet public/private, route table, Internet Gateway
- [x] `02-sg-ec2.jpg` — inbound rules `orderlite-ec2-sg` (80 dari 0.0.0.0/0, 22 dari EC2 Instance Connect 18.206.107.24/29)
- [x] `03-sg-rds.jpg` — inbound rules `orderlite-rds-sg` (3306 dari `orderlite-ec2-sg`)
- [x] `04-rds-connectivity.jpg` — RDS `orderlite-db`: endpoint, Publicly accessible = No, subnet group private
- [x] `05-ec2-running.jpg` — instance `orderlite-api` Running + IAM role `LabRole` (LabInstanceProfile)
- [x] `06-ec2-to-rds-mysql.jpg` — terminal EC2: `mysql -h <endpoint> ... SELECT VERSION();` berhasil
- [x] `07-schema.jpg` — `SHOW TABLES;` dan `SELECT * FROM orders;`
- [x] `08-health.jpg` — `curl http://<EC2_IP>/health` → `{"status":"ok","db":"connected"}`
- [x] `09-crud.jpg` — output `scripts/test-crud.sh` (create, read, update, delete)
- [ ] `10-rds-not-public.png` *(opsional)* — koneksi `mysql` dari laptop ke endpoint RDS timeout
