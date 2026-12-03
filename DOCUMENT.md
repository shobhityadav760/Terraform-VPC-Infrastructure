# Technical Documentation: AWS VPC Project with Terraform

> **Quick Overview:** For a short summary and repository overview, see **[README.md](README.md)**.
> **Author:** Shobhit Yadav | [LinkedIn](https://www.linkedin.com/in/raoshobhityadav40)

---

## 1. Project Introduction

This document explains how an AWS cloud network and two servers are built automatically using **Terraform** in the **Mumbai region (`ap-south-1`)**.

Instead of creating resources one by one in the AWS Console, Terraform reads simple `.tf` text files and builds everything in the right order. The goal is a clean two-tier setup:
1. A **public web server** running **Apache** that anyone can visit in a web browser.
2. A **private database server** running **MariaDB** that stays safely hidden from the public internet.

---

## 2. Project Objectives

- Automate the creation of a custom AWS network and EC2 servers using Terraform.
- Separate public-facing resources from private backend resources using two subnets.
- Allow web traffic (`HTTP`) to reach the web server while restricting `SSH` login to a trusted IP.
- Give the private database server outbound-only internet access via a NAT Gateway so it can install software updates.
- Automatically install and start Apache and MariaDB at server startup using `user_data` scripts.

---

## 3. Architecture Overview

Everything runs inside a single Availability Zone (`ap-south-1a`) in `ap-south-1`. *(Note: Because it uses one Availability Zone, this is a learning and demonstration architecture rather than a high-availability production setup.)*

```mermaid
flowchart LR
    subgraph External["Outside AWS"]
        Users["Website Visitors (HTTP 80)"]
        Admin["Admin Login (SSH 22)"]
        Repos["Software Update Servers"]
    end

    subgraph VPC["Amazon VPC: project-vpc (10.0.0.0/16)"]
        IGW["Internet Gateway (project-igw)"]

        subgraph PublicSubnet["Public Subnet: public_sub (10.0.1.0/24 | ap-south-1a)"]
            PubRT["Route Table: public-rt<br/>0.0.0.0/0 -> project-igw"]
            WebEC2["Web Server: pub (t3.micro)<br/>Apache HTTP Server<br/>SG: project-web-sg"]
            NAT["NAT Gateway: project-nat<br/>Elastic IP: project-nat-eip"]
        end

        subgraph PrivateSubnet["Private Subnet: private_sub (10.0.2.0/24 | ap-south-1a)"]
            PvtRT["Route Table: private-rt<br/>0.0.0.0/0 -> project-nat"]
            DBEC2["Database Server: pvt (t3.micro)<br/>MariaDB Server<br/>SG: project-database-sg"]
        end
    end

    Users -->|"TCP 80"| IGW
    Admin -->|"TCP 22"| IGW
    IGW <-->|"Two-way Traffic"| WebEC2
    WebEC2 -.->|"Internal VPC Path<br/>TCP 3306 Allowed"| DBEC2
    DBEC2 -->|"Outbound Only"| NAT
    NAT -->|"Uses Elastic IP"| IGW
    IGW -->|"Outbound"| Repos
```

### How Everything Communicates

1. **Visitors to Web Server:**
   `Internet → Internet Gateway → Public Subnet → Apache Web Server`
   Browser requests on port `80` enter through the Internet Gateway (`project-igw`), pass into `public_sub`, and reach the `pub` EC2 instance.

2. **Private Database Placement:**
   `Private Subnet → MariaDB Database Server`
   The `pvt` EC2 instance sits inside `private_sub` with no public IP address. Because there is no route from the Internet Gateway into `private_sub`, no one on the internet can reach the database directly.

3. **Private Server Outbound Updates:**
   `Private Subnet → NAT Gateway → Internet Gateway → Internet`
   When the private server needs to download packages (`mariadb105-server`), `private-rt` sends that outbound traffic to the NAT Gateway (`project-nat`). The NAT Gateway swaps the private IP for its Elastic IP and sends it out through the Internet Gateway. **Important:** The NAT Gateway only lets the private server reach *out* to the internet—it never lets anyone on the internet initiate a connection *in* to the private server.

4. **Web Server to Database Server:**
   Because both subnets share the same VPC (`10.0.0.0/16`), instances inside `public_sub` and `private_sub` can talk to each other privately over AWS internal networking. `project-database-sg` allows TCP port `3306` from `project-web-sg` so the web tier can connect to MariaDB. *(Note: Only infrastructure creation and the Apache website were tested in this project; live database queries between the web server and MariaDB were not tested.)*

---

## 4. AWS Region and Network Configuration

| Setting | Value | What It Means |
| :--- | :--- | :--- |
| **AWS Region** | `ap-south-1` | Asia Pacific (Mumbai) |
| **Availability Zone** | `ap-south-1a` | Physical data center zone hosting both subnets |
| **VPC CIDR** | `10.0.0.0/16` | Total IP range for the VPC (65,536 IPv4 addresses) |
| **Public Subnet CIDR** | `10.0.1.0/24` | IP range for public resources (256 IPv4 addresses; 251 usable in AWS) |
| **Private Subnet CIDR** | `10.0.2.0/24` | IP range for private resources (256 IPv4 addresses; 251 usable in AWS) |

---

## 5. VPC Configuration

A **Virtual Private Cloud (VPC)** is your own private, isolated network inside AWS. Think of it like your own virtual data center where you choose the IP addresses, split the network into rooms (subnets), and decide how traffic enters and leaves. Creating a custom VPC keeps your project organized and separate from AWS's default network.

In `aws.tf`, the VPC (`project-vpc`) has:
- **`cidr_block = "10.0.0.0/16"`:** Sets the overall network address range.
- **`enable_dns_support = true`:** Allows AWS DNS to resolve domain names inside the VPC.
- **`enable_dns_hostnames = true`:** Gives EC2 instances readable DNS hostnames.

---

## 6. Public and Private Subnets

Subnets divide the big VPC network into smaller sections for different security levels:

- **Public Subnet (`public_sub` — `10.0.1.0/24`):**
  A subnet is "public" because its route table connects to an Internet Gateway. Here, `map_public_ip_on_launch = true` automatically gives EC2 instances a public IP. We put the **Apache Web Server** and the **NAT Gateway** here because both need direct internet access.

- **Private Subnet (`private_sub` — `10.0.2.0/24`):**
  A subnet is "private" because it has no direct route to the Internet Gateway and does not assign public IPs. We put the **MariaDB Database Server** here to keep data protected from external attacks.

---

## 7. Internet Gateway

An **Internet Gateway (IGW)** is the main doorway between your VPC and the public internet.

In `aws.tf`, `project-igw` is attached to `project-vpc`. It handles two jobs:
1. Provides a path for internet traffic listed in the public route table (`0.0.0.0/0`).
2. Translates between private VPC IPs and public IPs as packets go in and out.

Without an Internet Gateway, nothing in the VPC could reach the internet or be reached by users.

---

## 8. NAT Gateway and Elastic IP

Even though the database server is private, it still needs to go online briefly when first created to download `mariadb105-server` packages.

- **Elastic IP (`project-nat-eip`):**
  A static, fixed public IPv4 address reserved in AWS. The NAT Gateway needs an Elastic IP so outbound traffic from the private subnet has a public address to travel under.

- **NAT Gateway (`project-nat`):**
  Placed inside the **public subnet (`public_sub`)** and linked to `project-nat-eip` (waiting for `project-igw` first via `depends_on`). When the private server requests an update from the internet, the NAT Gateway sends the request out and brings the reply back—while blocking anyone from reaching the private server from the outside.

---

## 9. Route Tables and Traffic Routing

Route tables act like street signs for network traffic, telling packets where to go next.

| Route Table | Connected Subnet | Destination | Target | What It Does |
| :--- | :--- | :--- | :--- | :--- |
| **Local Route** *(built-in)* | Both subnets | `10.0.0.0/16` | `local` | Lets servers in `public_sub` and `private_sub` talk inside the VPC |
| **`public-rt`** | `public_sub` | `0.0.0.0/0` | `project-igw` | Sends internet traffic directly through the Internet Gateway |
| **`private-rt`** | `private_sub` | `0.0.0.0/0` | `project-nat` | Sends outbound internet traffic through the NAT Gateway |

Both subnets are explicitly linked to their own route table so they don't fall back to the default main route table.

---

## 10. Security Groups

**Security Groups** work like virtual firewalls wrapped around each EC2 server. They are **stateful**, meaning if incoming traffic is allowed in, the server's reply is automatically allowed back out.

### Web Server Security Group (`project-web-sg`)

Attached to the `pub` server:

| Direction | Service / Protocol | Port | Allowed Source / Destination | Why It Is Allowed |
| :--- | :--- | :--- | :--- | :--- |
| **Inbound** | HTTP (`TCP`) | `80` | `0.0.0.0/0` | Lets anyone open the website in a browser |
| **Inbound** | SSH (`TCP`) | `22` | `var.admin_cidr` | Lets only the trusted admin IP log in via SSH |
| **Outbound** | All Traffic (`-1`) | All | `0.0.0.0/0` | Allows web responses and software downloads |

### Database Server Security Group (`project-database-sg`)

Attached to the `pvt` server:

| Direction | Service / Protocol | Port | Allowed Source / Destination | Why It Is Allowed |
| :--- | :--- | :--- | :--- | :--- |
| **Inbound** | MariaDB / MySQL (`TCP`) | `3306` | `project-web-sg` | Allows database connections **only** from the web server's Security Group |
| **Outbound** | All Traffic (`-1`) | All | `0.0.0.0/0` | Allows outbound software updates via the NAT Gateway |

Using `project-web-sg` as the source (instead of an open IP range) ensures only the web tier can knock on port `3306`.

---

## 11. EC2 Instance Configuration

In `compute.tf`, Terraform automatically finds the latest official **Amazon Linux 2023** image (`al2023-ami-2023.*-x86_64`) and launches two `t3.micro` servers using the `project` SSH key pair:

| Setting | Web Server (`pub`) | Database Server (`pvt`) |
| :--- | :--- | :--- |
| **Tags** | `Name = "pub"`, `Role = "WebServer"` | `Name = "pvt"`, `Role = "DatabaseServer"` |
| **Instance Size** | `t3.micro` | `t3.micro` |
| **Operating System** | Amazon Linux 2023 (`x86_64`) | Amazon Linux 2023 (`x86_64`) |
| **Subnet** | `public_sub` (`10.0.1.0/24`) | `private_sub` (`10.0.2.0/24`) |
| **Public IP** | Yes (`true`) | No (`false`) |
| **Security Group** | `project-web-sg` | `project-database-sg` |
| **Installed App** | Apache HTTP Server (`httpd`) | MariaDB (`mariadb105-server`) |

---

## 12. Apache Web Server Deployment

The web server (`pub`) lives in the **public subnet** because users on the internet need a public IP address and port `80` access to load the webpage.

At first boot, `user_data` runs these commands automatically:

```bash
#!/bin/bash
dnf install -y httpd
systemctl enable --now httpd
echo "My First Terraform Project" > /var/www/html/index.html
```

This installs Apache (`httpd`), turns it on immediately (and on reboots), and creates a simple homepage displaying `My First Terraform Project`.

---

## 13. MariaDB Database Server

The database server (`pvt`) lives in the **private subnet** because databases hold sensitive data and should never sit directly on the public internet.

At first boot, `user_data` runs these commands automatically:

```bash
#!/bin/bash
dnf install -y mariadb105-server
systemctl enable --now mariadb
```

Even without a public IP, `dnf install` succeeds because `private-rt` sends the download request out through the NAT Gateway (`project-nat`) and Internet Gateway (`project-igw`).

---

## 14. AWS Infrastructure Verification

These AWS Console screenshots confirm that every component was created accurately by Terraform.

### 14.1 AWS VPC Dashboard

![AWS VPC Dashboard](<screenshots/01-vpc-dashboard.png>)

Shows the VPC (`10.0.0.0/16`) created in the Asia Pacific (Mumbai) `ap-south-1` region in the `Available` state, with DNS hostnames and DNS resolution enabled.

### 14.2 VPC Resource Mapping

![VPC Resource Mapping](<screenshots/02-vpc-resource-mapping.png>)

Shows the visual map linking the VPC to `public_sub` and `private_sub` in `ap-south-1a`, along with their connected route tables (`public-rt` and `private-rt`).

### 14.3 Public Subnet

![Public Subnet](<screenshots/04-public-subnet.png>)

Confirms `public_sub` (`10.0.1.0/24`) in `ap-south-1a` has **Auto-assign public IPv4 address** set to `Yes` and uses `public-rt`.

### 14.4 Private Subnet

![Private Subnet](<screenshots/03-private-subnet.png>)

Confirms `private_sub` (`10.0.2.0/24`) in `ap-south-1a` has **Auto-assign public IPv4 address** set to `No` and uses `private-rt`.

### 14.5 Internet Gateway

![Internet Gateway](<screenshots/05-internet-gateway.png>)

Confirms `project-igw` is created and `Attached` to the project VPC.

### 14.6 NAT Gateway

![NAT Gateway](<screenshots/06-nat-gateway.png>)

Confirms `project-nat` is a `Public` NAT Gateway in the `Available` state, ready to handle outbound traffic from `private_sub`.

### 14.7 EC2 Instances Overview

![EC2 Instances](<screenshots/08-ec2-instances.png>)

Shows both `pub` and `pvt` running as `t3.micro` instances in `ap-south-1a` with `3/3 checks passed`. Only `pub` has a Public IPv4 DNS address.

### 14.8 AWS Web Server Instance Details

![AWS Web Server Instance Details](<screenshots/aws webserver.png>)

Confirms the `pub` instance is running inside `public_sub` with both a private IP in `10.0.1.0/24` and an auto-assigned public IPv4 address.

### 14.9 AWS Database Server Instance Details

![AWS Database Server Instance Details](<screenshots/aws databases server.png>)

Confirms the `pvt` instance is running inside `private_sub` with only a private IP in `10.0.2.0/24` and no public IP or public DNS name.

### 14.10 Web Server Security Group

![Web Server Security Group](<screenshots/aws webserver security group.png>)

Confirms `project-web-sg` allows inbound HTTP (`80`) and SSH (`22`).

### 14.11 Database Server Security Group

![Database Server Security Group](<screenshots/aws databases server security group.png>)

Confirms `project-database-sg` has a single inbound rule allowing MySQL/MariaDB (`3306`) exclusively from the web Security Group.

---

## 15. Web Server Testing

### Apache Website Check

![Apache Web Server Website](<screenshots/09-web-server-website.png>)

Visiting the public IP address of the `pub` EC2 instance (`http://<public_ip>`) in a browser displays **`My First Terraform Project`**. This confirms that the Internet Gateway, `public-rt`, `project-web-sg` (port `80`), and the Apache `user_data` setup all work together properly.

---

## 16. Terraform Project File Explanation

Each `.tf` file handles one clear part of the project. Together, they let you deploy the whole environment with `terraform init`, `terraform plan`, and `terraform apply`.

| File | What It Does |
| :--- | :--- |
| **`version.tf`** | Sets the AWS provider version (`hashicorp/aws ~> 6.0`) so Terraform uses a compatible plugin. |
| **`credentials.tf`** | Configures the AWS provider in `ap-south-1` with the credentials needed to talk to AWS. |
| **`variable.tf`** | Defines reusable inputs (`aws_region`, `admin_cidr`, `public_key_path`). |
| **`terraform.tfvars`** | Supplies the actual input values (such as `admin_cidr` and `public_key_path`) when running Terraform. |
| **`aws.tf`** | Builds the VPC, public/private subnets, Internet Gateway, Elastic IP, NAT Gateway, and route tables. |
| **`security.tf`** | Creates `project-web-sg` and `project-database-sg` firewall rules. |
| **`keypair.tf`** | Uploads your local SSH public key (`var.public_key_path`) to AWS as the `project` key pair. |
| **`compute.tf`** | Looks up the latest Amazon Linux 2023 AMI and creates the `pub` and `pvt` EC2 servers with `user_data`. |
| **`output.tf`** | Prints helpful details (`vpc_id`, `public_ip`, `private_ip`, `website_url`) after deployment finishes. |

### How Terraform Automates Everything

Terraform reads all `.tf` files together, figures out which resources depend on others (for example, subnets need the VPC first, and EC2 servers need the subnets and Security Groups first), and creates everything in the exact right order automatically.

---

## 17. Security Considerations

- **Restricted SSH:** Port `22` only accepts connections from `var.admin_cidr`, blocking random internet login attempts.
- **No Public Database Exposure:** The database server sits in `private_sub` with no public IP, and port `3306` is never opened to `0.0.0.0/0`.
- **Security Group Referencing:** `project-database-sg` trusts `project-web-sg` by ID rather than broad IP ranges.
- **Protect AWS Credentials:** Never commit AWS access keys or secret keys to GitHub. Prefer environment variables, AWS CLI profiles, or IAM roles.
- **Protect SSH Private Keys:** Keep your SSH private key safe on your own machine (`chmod 400`) and never upload it to a repository.
- **Exclude Sensitive Files:** Keep `terraform.tfstate`, `terraform.tfstate.backup`, and sensitive `.tfvars` files out of version control using `.gitignore`.

---

## 18. Technologies Used

- **Amazon Web Services (AWS):** Cloud platform running the network and servers (`ap-south-1`).
- **Terraform:** Infrastructure as Code tool used to define and build resources.
- **Infrastructure as Code (IaC):** Managing cloud setups with repeatable code files instead of manual clicks.
- **Amazon VPC:** Isolated private cloud network (`10.0.0.0/16`).
- **Amazon EC2:** Virtual cloud servers (`t3.micro`).
- **Internet Gateway & NAT Gateway:** Gateways for public access and safe private outbound updates.
- **Elastic IP:** Static public IPv4 address attached to the NAT Gateway.
- **Linux (Amazon Linux 2023):** Server operating system.
- **Apache HTTP Server & MariaDB:** Web server and database software installed on the EC2 instances.

---

## 19. Challenges and Learning Outcomes

- **Public vs. Private Routing:** Learned that a subnet becomes public or private based on whether its route table points to an Internet Gateway or a NAT Gateway.
- **Resource Order (`depends_on`):** Learned how Terraform automatically orders dependencies and when `depends_on` is needed (like waiting for the Internet Gateway before creating the NAT Gateway).
- **Safe Private Installs:** Saw firsthand how a private EC2 server with no public IP can still install `mariadb105-server` through a NAT Gateway.
- **Dynamic AMI Lookup:** Used `data "aws_ami"` instead of hardcoding AMI IDs so the code stays up to date.

---

## 20. Future Scope

- **Multi-AZ Setup:** Spread subnets and servers across two or more Availability Zones with a Load Balancer for high availability.
- **Reusable Modules:** Split networking and compute code into reusable Terraform modules.
- **CI/CD with GitHub Actions:** Automatically run `terraform fmt`, `terraform validate`, and `terraform plan` on every push.
- **Remote State in S3:** Move `terraform.tfstate` to an encrypted Amazon S3 bucket for safer team collaboration.
- **CloudWatch Monitoring:** Add Amazon CloudWatch alerts and VPC Flow Logs to monitor traffic and server health.
- **Tighter Rules & Checks:** Add tools like `tflint` or `checkov` and replace SSH with AWS Systems Manager (SSM) Session Manager.

---

## 21. Conclusion

This project puts core AWS networking and Terraform skills into practice—automating a clean VPC, separating public and private tiers, securing traffic with route tables and Security Groups, and launching working Apache and MariaDB servers with zero manual setup.

---

**Author:** Shobhit Yadav — [Connect on LinkedIn](https://www.linkedin.com/in/raoshobhityadav40)
