# Terraform AWS VPC Infrastructure Project

[![AWS](https://img.shields.io/badge/AWS-ap--south--1-FF9900?style=for-the-badge&logo=amazonaws&logoColor=white)](https://aws.amazon.com/)
[![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![Amazon VPC](https://img.shields.io/badge/Amazon%20VPC-10.0.0.0%2F16-2496ED?style=for-the-badge&logo=amazon-aws&logoColor=white)](https://aws.amazon.com/vpc/)
[![Amazon EC2](https://img.shields.io/badge/Amazon%20EC2-Amazon%20Linux%202023-EC7211?style=for-the-badge&logo=amazon-ec2&logoColor=white)](https://aws.amazon.com/ec2/)
[![Apache](https://img.shields.io/badge/Apache-HTTP%20Server-D22128?style=for-the-badge&logo=apache&logoColor=white)](https://httpd.apache.org/)
[![MariaDB](https://img.shields.io/badge/MariaDB-Database-003545?style=for-the-badge&logo=mariadb&logoColor=white)](https://mariadb.org/)

> **Author:** Shobhit Yadav | [LinkedIn](https://www.linkedin.com/in/raoshobhityadav40)
> **Want the full step-by-step technical guide?** Read **[DOCUMENT.md](DOCUMENT.md)** for detailed explanations of every AWS resource, Terraform file, and screenshot.

---

## 1. Project Overview

This project uses **Terraform** (Infrastructure as Code) to automatically build a secure AWS network and two servers in the **Mumbai region (`ap-south-1`)**.

Instead of clicking around in the AWS Console, everything is written in simple configuration files. The setup creates a private network (VPC) split into two parts:
- A **public subnet** (`10.0.1.0/24`) for an **Apache Web Server** that visitors can reach from the internet.
- A **private subnet** (`10.0.2.0/24`) for a **MariaDB Database Server** that stays hidden from the internet.

---

## 2. Project Objectives

- Build AWS networking, security rules, and EC2 servers automatically with Terraform.
- Keep the web server public and the database server completely private.
- Allow visitors to view the website on HTTP (port `80`) while locking down SSH access (port `22`) to a trusted admin IP.
- Give the private database server outbound-only internet access (via a NAT Gateway) so it can download software updates safely.
- Automatically install and start Apache and MariaDB when the servers boot up.

---

## 3. Architecture Overview

Both subnets live inside one Availability Zone (`ap-south-1a`) in the Mumbai region:

```mermaid
flowchart TB
    Internet(["Internet Users"])
    Admin(["Admin SSH (Port 22)"])

    subgraph VPC["Amazon VPC (10.0.0.0/16) — ap-south-1"]
        IGW["Internet Gateway<br/>(project-igw)"]

        subgraph AZ["Availability Zone: ap-south-1a"]
            subgraph PubSub["Public Subnet (10.0.1.0/24) — public_sub"]
                NAT["NAT Gateway + Elastic IP<br/>(project-nat / project-nat-eip)"]
                Web["Web Server: pub (t3.micro)<br/>Apache HTTP Server<br/>SG: project-web-sg"]
            end

            subgraph PvtSub["Private Subnet (10.0.2.0/24) — private_sub"]
                DB["Database Server: pvt (t3.micro)<br/>MariaDB Server<br/>SG: project-database-sg"]
            end
        end
    end

    Internet <-->|"HTTP (80)"| IGW
    Admin -->|"SSH (22)"| IGW
    IGW <-->|"public-rt (0.0.0.0/0)"| Web
    Web -.->|"Port 3306 allowed inside VPC"| DB
    DB -->|"private-rt (0.0.0.0/0)"| NAT
    NAT -->|"Outbound via IGW"| IGW
```

**How Traffic Flows:**
- **Website Traffic:** `Internet → Internet Gateway → Public Subnet → Apache Web Server`
- **Database Placement:** `Private Subnet → MariaDB Database Server` (no public IP, cannot be reached directly from the internet)
- **Private Outbound Updates:** `Private Subnet → NAT Gateway → Internet Gateway → Internet` (outbound-only path for installing packages)

---

## 4. Key Features

- **Clean Terraform Layout:** Organizes AWS provider, variables, networking, security, key pair, compute, and outputs into separate files.
- **Public & Private Separation:** Only the web server gets a public IP; the database server stays internal.
- **Smart Firewall Rules:** The database Security Group only accepts traffic on port `3306` from the web server's Security Group.
- **Auto-Setup on Boot:** Uses `user_data` scripts to automatically install Apache and MariaDB on Amazon Linux 2023.
- **Helpful Outputs:** Prints the VPC ID, web server public IP, database private IP, and website URL once deployed.

---

## 5. AWS Infrastructure Summary

| Resource | Name / Tag | Simple Description |
| :--- | :--- | :--- |
| **Region** | `ap-south-1` | AWS Asia Pacific (Mumbai) |
| **VPC** | `project-vpc` | Main virtual network (`10.0.0.0/16`) with DNS enabled |
| **Public Subnet** | `public_sub` | `10.0.1.0/24` in `ap-south-1a` (auto-assigns public IPs) |
| **Private Subnet** | `private_sub` | `10.0.2.0/24` in `ap-south-1a` (no public IPs) |
| **Internet Gateway** | `project-igw` | Connects the VPC to the internet |
| **NAT Gateway & EIP** | `project-nat`, `project-nat-eip` | Lets the private server download updates safely |
| **Route Tables** | `public-rt`, `private-rt` | `public-rt` sends traffic to IGW; `private-rt` sends traffic to NAT |
| **Web Security Group** | `project-web-sg` | Allows HTTP (`80`) from anywhere and SSH (`22`) from admin IP only |
| **DB Security Group** | `project-database-sg` | Allows MariaDB (`3306`) only from `project-web-sg` |
| **SSH Key Pair** | `project` | Public key uploaded for secure server login |
| **Web Server EC2** | `pub` (`WebServer`) | `t3.micro` (Amazon Linux 2023) running Apache HTTP Server |
| **Database EC2** | `pvt` (`DatabaseServer`) | `t3.micro` (Amazon Linux 2023) running MariaDB |

---

## 6. Technologies Used

- **Cloud:** Amazon Web Services (AWS)
- **IaC Tool:** Terraform (`hashicorp/aws ~> 6.0`)
- **Networking:** Amazon VPC, Subnets, Internet Gateway, NAT Gateway, Elastic IP, Route Tables, Security Groups
- **Compute & OS:** Amazon EC2 (`t3.micro`), Amazon Linux 2023
- **Services:** Apache HTTP Server (`httpd`), MariaDB (`mariadb105-server`)

---

## 7. Project Structure

```text
terraform-vpc-project/
│
├── aws.tf
├── compute.tf
├── credentials.tf
├── keypair.tf
├── output.tf
├── security.tf
├── terraform.tfvars
├── variable.tf
├── version.tf
│
├── Images/
│   ├── AWS Console VPC Dashboard.png
│   ├── AWS EC2 instance.png
│   ├── AWS VPC Resource mapping.png
│   ├── AWS VPC public subnet.png
│   ├── AWS database server sg.png
│   ├── AWS database server.png
│   ├── AWS internet gateway.png
│   ├── AWS nat gateway.png
│   ├── AWS web server sg.png
│   ├── AWS web server.png
│   ├── VPC private Subnet .png
│   └── Webserver website.png
│
├── README.md
└── DOCUMENT.md
```

---

## 8. Project Screenshots

Here are a few highlights from the AWS Console and live website (all 12 screenshots are explained in [DOCUMENT.md](DOCUMENT.md)):

### VPC Resource Mapping

![VPC Resource Mapping](<Images/AWS VPC Resource mapping.png>)

*Shows how `public_sub` connects to `public-rt` and `private_sub` connects to `private-rt` inside `ap-south-1a`.*

### Running EC2 Instances

![EC2 Instances](<Images/AWS EC2 instance.png>)

*Shows both `pub` (with a public DNS address) and `pvt` (with no public address) running and passing health checks.*

### Live Apache Web Page

![Apache Web Server Website](<Images/Webserver website.png>)

*Opening the web server's public IP in a browser displays `My First Terraform Project`.*

---

## 9. Security Highlights

- **Locked-Down SSH:** Port `22` is only open to the administrator's IP (`var.admin_cidr`), not the whole internet.
- **Hidden Database:** The MariaDB server sits in the private subnet with no public IP address.
- **Tight Port `3306` Access:** Only the web server's Security Group can reach the database port.
- **Safe Secrets Handling:** AWS keys, SSH private keys, and `.tfstate` files are never shared in documentation or public repos.

---

## 10. Future Scope

- Deploy across multiple Availability Zones for high availability.
- Turn the Terraform files into reusable modules.
- Add GitHub Actions CI/CD to automate Terraform checks and deployments.
- Store Terraform state remotely in Amazon S3.
- Monitor servers and network traffic with Amazon CloudWatch.
- Further tighten outbound Security Group rules and add automated validation tools.

---

## 11. Conclusion

This project shows how to build a clean, secure two-tier AWS VPC environment from scratch using Terraform—covering subnet design, internet vs. NAT routing, Security Group isolation, and automated server setup.

---

## 12. Detailed Documentation & Author

- **Full Technical Guide:** **[Read DOCUMENT.md](DOCUMENT.md)** for the complete walkthrough and all 12 verification screenshots.
- **Author:** Shobhit Yadav — Connect on [LinkedIn](https://www.linkedin.com/in/raoshobhityadav40)
