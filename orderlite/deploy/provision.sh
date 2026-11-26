#!/usr/bin/env bash
# OrderLite - provision AWS infrastructure (Track A: EC2 + RDS MySQL) with AWS CLI.
# Run in AWS CloudShell (us-east-1). Creates: VPC, 4 subnets, IGW, route tables,
# 2 security groups, DB subnet group, RDS MySQL, EC2 (bootstrapped via user data).
set -euo pipefail
export AWS_DEFAULT_REGION=us-east-1
REPO_URL="${REPO_URL:-https://github.com/bayu-rmtkrnia/orderlite-cc.git}"

tag() { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2},{Key=Project,Value=orderlite}]"; }

echo "== VPC"
VPC=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --tag-specifications "$(tag vpc orderlite-vpc)" --query Vpc.VpcId --output text)
aws ec2 modify-vpc-attribute --vpc-id "$VPC" --enable-dns-hostnames
IGW=$(aws ec2 create-internet-gateway --tag-specifications "$(tag internet-gateway orderlite-igw)" --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --vpc-id "$VPC" --internet-gateway-id "$IGW"

sub() { aws ec2 create-subnet --vpc-id "$VPC" --cidr-block "$1" --availability-zone "$2" --tag-specifications "$(tag subnet "$3")" --query Subnet.SubnetId --output text; }
PUB1=$(sub 10.0.1.0/24  us-east-1a orderlite-subnet-public1-us-east-1a)
PUB2=$(sub 10.0.2.0/24  us-east-1b orderlite-subnet-public2-us-east-1b)
PRI1=$(sub 10.0.11.0/24 us-east-1a orderlite-subnet-private1-us-east-1a)
PRI2=$(sub 10.0.12.0/24 us-east-1b orderlite-subnet-private2-us-east-1b)
aws ec2 modify-subnet-attribute --subnet-id "$PUB1" --map-public-ip-on-launch
aws ec2 modify-subnet-attribute --subnet-id "$PUB2" --map-public-ip-on-launch

RTB_PUB=$(aws ec2 create-route-table --vpc-id "$VPC" --tag-specifications "$(tag route-table orderlite-rtb-public)" --query RouteTable.RouteTableId --output text)
aws ec2 create-route --route-table-id "$RTB_PUB" --destination-cidr-block 0.0.0.0/0 --gateway-id "$IGW" >/dev/null
aws ec2 associate-route-table --route-table-id "$RTB_PUB" --subnet-id "$PUB1" >/dev/null
aws ec2 associate-route-table --route-table-id "$RTB_PUB" --subnet-id "$PUB2" >/dev/null
RTB_PRI=$(aws ec2 create-route-table --vpc-id "$VPC" --tag-specifications "$(tag route-table orderlite-rtb-private)" --query RouteTable.RouteTableId --output text)
aws ec2 associate-route-table --route-table-id "$RTB_PRI" --subnet-id "$PRI1" >/dev/null
aws ec2 associate-route-table --route-table-id "$RTB_PRI" --subnet-id "$PRI2" >/dev/null

echo "== Security groups"
EC2SG=$(aws ec2 create-security-group --group-name orderlite-ec2-sg --description "Web and SSH for OrderLite API" --vpc-id "$VPC" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id "$EC2SG" --ip-permissions \
  'IpProtocol=tcp,FromPort=80,ToPort=80,IpRanges=[{CidrIp=0.0.0.0/0,Description="API from internet"}]' \
  'IpProtocol=tcp,FromPort=22,ToPort=22,IpRanges=[{CidrIp=18.206.107.24/29,Description="EC2 Instance Connect us-east-1"}]' >/dev/null
RDSSG=$(aws ec2 create-security-group --group-name orderlite-rds-sg --description "MySQL only from orderlite-ec2-sg" --vpc-id "$VPC" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id "$RDSSG" --ip-permissions \
  "IpProtocol=tcp,FromPort=3306,ToPort=3306,UserIdGroupPairs=[{GroupId=$EC2SG,Description=\"MySQL from EC2 SG only\"}]" >/dev/null

echo "== RDS"
aws rds create-db-subnet-group --db-subnet-group-name orderlite-db-subnets \
  --db-subnet-group-description "Private subnets for OrderLite RDS" --subnet-ids "$PRI1" "$PRI2" >/dev/null
# Random master password, readable only by you: cat ~/orderlite-rds-master.txt
( umask 077; openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | head -c 20 > ~/orderlite-rds-master.txt )
aws rds create-db-instance --db-instance-identifier orderlite-db --engine mysql \
  --db-instance-class db.t4g.micro --allocated-storage 20 --storage-type gp2 \
  --master-username admin --master-user-password "$(cat ~/orderlite-rds-master.txt)" \
  --db-subnet-group-name orderlite-db-subnets --vpc-security-group-ids "$RDSSG" \
  --no-publicly-accessible --no-multi-az --backup-retention-period 1 --storage-encrypted \
  --tags Key=Project,Value=orderlite --query DBInstance.DBInstanceStatus --output text

echo "== EC2"
AMI=$(aws ec2 describe-images --owners amazon --filters 'Name=name,Values=al2023-ami-2023*-x86_64' 'Name=state,Values=available' \
  --query 'sort_by(Images,&CreationDate)[-1].ImageId' --output text)
cat > /tmp/orderlite-userdata.sh <<EOF
#!/bin/bash
set -x
dnf install -y nodejs git
dnf install -y https://dev.mysql.com/get/mysql84-community-release-el9-1.noarch.rpm && dnf install -y mysql-community-client || dnf install -y mariadb105
sudo -u ec2-user git clone $REPO_URL /home/ec2-user/orderlite-cc
if [ -d /home/ec2-user/orderlite-cc/orderlite ]; then ln -s /home/ec2-user/orderlite-cc/orderlite /home/ec2-user/orderlite; else ln -s /home/ec2-user/orderlite-cc /home/ec2-user/orderlite; fi
chown -h ec2-user:ec2-user /home/ec2-user/orderlite
cd /home/ec2-user/orderlite && sudo -u ec2-user npm install --omit=dev
cp deploy/orderlite.service /etc/systemd/system/ && systemctl daemon-reload
EOF
EC2=$(aws ec2 run-instances --image-id "$AMI" --instance-type t3.micro --key-name vockey \
  --subnet-id "$PUB1" --security-group-ids "$EC2SG" --iam-instance-profile Name=LabInstanceProfile \
  --user-data file:///tmp/orderlite-userdata.sh --tag-specifications "$(tag instance orderlite-api)" \
  --query 'Instances[0].InstanceId' --output text)

cat > ~/orderlite-ids.env <<EOF
VPC=$VPC
IGW=$IGW
PUB1=$PUB1
PUB2=$PUB2
PRI1=$PRI1
PRI2=$PRI2
EC2SG=$EC2SG
RDSSG=$RDSSG
EC2=$EC2
EOF
echo "== DONE (RDS needs ~10 min). IDs saved to ~/orderlite-ids.env"
cat ~/orderlite-ids.env
