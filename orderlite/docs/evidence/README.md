# AWS Evidence

Simpan screenshot di folder ini dengan nama berikut, lalu centang.

- [ ] `01-vpc-resource-map.png` — VPC `orderlite-vpc`: subnet public/private, route table, Internet Gateway
- [ ] `02-sg-ec2.png` — inbound rules `orderlite-ec2-sg` (80 dari 0.0.0.0/0, 22 dari My IP)
- [ ] `03-sg-rds.png` — inbound rules `orderlite-rds-sg` (3306 dari `orderlite-ec2-sg`)
- [ ] `04-rds-connectivity.png` — RDS `orderlite-db`: endpoint, Publicly accessible = No, subnet group private
- [ ] `05-ec2-running.png` — instance `orderlite-api` Running + IAM role `LabRole` (LabInstanceProfile)
- [ ] `06-ec2-to-rds-mysql.png` — terminal EC2: `mysql -h <endpoint> ... SELECT VERSION();` berhasil
- [ ] `07-schema.png` — `SHOW TABLES;` dan `SELECT * FROM orders;`
- [ ] `08-health.png` — `curl http://<EC2_IP>/health` → `{"status":"ok","db":"connected"}`
- [ ] `09-crud.png` — output `scripts/test-crud.sh` (create, read, update, delete)
- [ ] `10-rds-not-public.png` *(opsional)* — koneksi `mysql` dari laptop ke endpoint RDS timeout
