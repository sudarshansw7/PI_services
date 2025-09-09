provider "aws" {
  secret_key = ""
  access_key = ""
  region = "us-east-1"
}
# VPC for PI-Services
resource "aws_vpc" "mainvpc" {
  cidr_block           = var.cidr_block
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "PI-Services"
  }
}

# Public Subnet 1 in us-east-1a
resource "aws_subnet" "public_subnet_1" {
  vpc_id                  = aws_vpc.mainvpc.id
  cidr_block              = var.subnet_cidr_pub_1
  availability_zone       = var.availability_zone_Pub-1
  map_public_ip_on_launch = true

  tags = {
    Name = "PublicSubnet-A"
  }
}

# Public Subnet 2 in us-east-1b
resource "aws_subnet" "public_subnet_2" {
  vpc_id                  = aws_vpc.mainvpc.id
  cidr_block              = var.subnet_cidr_pub_2
  availability_zone       = var.availability_zone_Pub-2
  map_public_ip_on_launch = true

  tags = {
    Name = "PublicSubnet-B"
  }
}

# Private Subnet 1 in us-east-1a
resource "aws_subnet" "private_subnet_1" {
  vpc_id                  = aws_vpc.mainvpc.id
  cidr_block              = var.subnet_cidr_pvt_1
  availability_zone       = var.availability_zone_Pvt-1
  map_public_ip_on_launch = false

  tags = {
    Name = "PrivateSubnet-A"
  }
}

# Private Subnet 2 in us-east-1b
resource "aws_subnet" "private_subnet_2" {
  vpc_id                  = aws_vpc.mainvpc.id
  cidr_block              = var.subnet_cidr_pvt_2
  availability_zone       = var.availability_zone_Pvt-2
  map_public_ip_on_launch = false

  tags = {
    Name = "PrivateSubnet-B"
  }
}
# Public Route Table
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.mainvpc.id

  tags = {
    Name = "PublicRouteTable"
  }
}
# Private Route Table
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.mainvpc.id

  tags = {
    Name = "PrivateRouteTable"
  }
}
# Associate Public Subnet 1
resource "aws_route_table_association" "pub_assoc_1" {
  subnet_id      = aws_subnet.public_subnet_1.id
  route_table_id = aws_route_table.public_rt.id
}
# Associate Public Subnet 2
resource "aws_route_table_association" "pub_assoc_2" {
  subnet_id      = aws_subnet.public_subnet_2.id
  route_table_id = aws_route_table.public_rt.id
}
# Associate Private Subnet 1
resource "aws_route_table_association" "pvt_assoc_1" {
  subnet_id      = aws_subnet.private_subnet_1.id
  route_table_id = aws_route_table.private_rt.id
}
# Associate Private Subnet 2
resource "aws_route_table_association" "pvt_assoc_2" {
  subnet_id      = aws_subnet.private_subnet_2.id
  route_table_id = aws_route_table.private_rt.id
}
# Creation of InterNetGateWay
resource "aws_internet_gateway" "myigw" {
  vpc_id = aws_vpc.mainvpc.id
  tags = {
    Name = "MY-PI-IGW"
  }
}
# Route for internet access
resource "aws_route" "public_route" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.myigw.id
}
# Elastic IP for NAT Gateway
resource "aws_eip" "nat_eip" {
  domain = "vpc"   # Use "vpc" instead of vpc = true

  tags = {
    Name = "NAT-EIP"
  }
}

# NAT Gateway in Public Subnet 1
resource "aws_nat_gateway" "nat_gw" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public_subnet_1.id  # Public subnet

  tags = {
    Name = "MyNATGateway"
  }
}
# Route for Private Subnets to NAT Gateway
resource "aws_route" "private_route" {
  route_table_id         = aws_route_table.private_rt.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat_gw.id
}
# EC2 Instance in Public Subnet 1 (us-east-1a)
resource "aws_instance" "public_instance_1" {
  ami                    = var.ami
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public_subnet_1.id
  associate_public_ip_address = true   # Ensure public IP
  vpc_security_group_ids = [aws_security_group.mysg.id]
  key_name = "viriginia_key"
  tags = {
    Name = "PublicInstance-AZ1"
  }
}

# EC2 Instance in Public Subnet 2 (us-east-1b)
resource "aws_instance" "public_instance_2" {
  ami                    = var.ami
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public_subnet_2.id
  associate_public_ip_address = true   # Ensure public IP
  vpc_security_group_ids = [aws_security_group.mysg.id]
  key_name = "viriginia_key"
  tags = {
    Name = "PublicInstance-AZ2"
  }
}
# creation of security groups
resource "aws_security_group" "mysg" {
  vpc_id      = aws_vpc.mainvpc.id
  name = "mysg"
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
                              # RDS creation in private subnets #
# RDS security Groups
resource "aws_security_group" "rds_sg" {
  name        = "rds-sg"
  description = "Allow Oracle access from EC2"
  vpc_id      = aws_vpc.mainvpc.id

  ingress {
    description     = "Oracle access"
    from_port       = 1521
    to_port         = 1521
    protocol        = "tcp"
    security_groups = [aws_security_group.mysg.id] # Allow only from EC2 SG
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "RDS-SG"
  }
}

# create db_subnet groups
resource "aws_db_subnet_group" "oracle_db_subnet_group" {
  name       = "oracle-db-subnet-group"
  subnet_ids = [
    aws_subnet.private_subnet_1.id,
    aws_subnet.private_subnet_2.id
  ]

  tags = {
    Name = "OracleDBSubnetGroup"
  }
}
# creating oracle RDS
resource "aws_db_instance" "oracle_rds" {
  identifier             = "oracle-db"
  allocated_storage      = 20
  storage_type           = "gp2"
  engine                 = "oracle-se2"    # Oracle Standard Edition 2
  engine_version         = "19.0.0.0.ru-2022-10.rur-2022-10.r1" # Example version
  instance_class         = "db.t3.medium"
  username               = "admin"
  password               = "AdminPass123!" # Use SSM or Secrets Manager in prod
  db_subnet_group_name   = aws_db_subnet_group.oracle_db_subnet_group.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  multi_az               = true
  publicly_accessible    = false
  skip_final_snapshot    = true
  license_model          = "license-included"
  tags = {
    Name = "OracleRDS"
  }
}

# Launch Template (your code, unchanged except formatting)
resource "aws_launch_template" "web_template" {
  name_prefix   = "web-template"
  image_id      = "ami-045df81180f6d1c04"   # replace with your AMI
  instance_type = "t2.micro"
  key_name      = "viriginia_key"           # replace with your key

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.mysg.id]
  }
    # User data script (example: install Apache & write a test page)
  user_data = base64encode(<<-EOT
            #!/bin/bash
            sudo apt-get update -y
            sudo apt-get install -y docker.io
            systemctl start docker
            systemctl enable docker

            # Get launch index (0-based) and convert to n1, n2...
            INDEX=$(curl -s http://169.254.169.254/latest/meta-data/ami-launch-index)
            NAME="n$((INDEX+1))"
            docker run --name "$NAME" -d -p 8080:8080 myapp
            EOT
)


  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "WebServer"
    }
  }
}

# Auto Scaling Group (fixed subnet references)
resource "aws_autoscaling_group" "web_asg" {
  name                      = "web-asg"
  desired_capacity          = 2
  max_size                  = 4
  min_size                  = 1
  health_check_type         = "EC2"
  vpc_zone_identifier       = [
    aws_subnet.public_subnet_1.id,
    aws_subnet.public_subnet_2.id
  ]

  launch_template {
    id      = aws_launch_template.web_template.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "Web-ASG"
    propagate_at_launch = true
  }
}

# Security Group for ALB
resource "aws_security_group" "alb_sg" {
  name   = "alb-sg"
  vpc_id = aws_vpc.mainvpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"] # allow HTTP
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "ALB-SG"
  }
}

# Application Load Balancer
resource "aws_lb" "app_alb" {
  name               = "app-alb"
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = [
    aws_subnet.public_subnet_1.id,
    aws_subnet.public_subnet_2.id
  ]

  tags = {
    Name = "App-ALB"
  }
}

# Target Group
resource "aws_lb_target_group" "app_tg" {
  name     = "app-tg"
  port     = 8080
  protocol = "HTTP"
  vpc_id   = aws_vpc.mainvpc.id

  health_check {
    path                = "/"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 5
    unhealthy_threshold = 2
    matcher             = "200"
  }

  tags = {
    Name = "App-TG"
  }
}

# Listener
resource "aws_lb_listener" "http_listener" {
  load_balancer_arn = aws_lb.app_alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app_tg.arn
  }
}

# Attach ASG to Target Group
resource "aws_autoscaling_attachment" "asg_alb" {
  autoscaling_group_name = aws_autoscaling_group.web_asg.name
  lb_target_group_arn    = aws_lb_target_group.app_tg.arn
}





















