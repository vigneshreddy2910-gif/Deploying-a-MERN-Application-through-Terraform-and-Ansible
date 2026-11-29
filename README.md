# TravelMemory — Automated MERN Deployment on AWS

**Infrastructure as Code with Terraform | Configuration management with Ansible**

## 1. Project overview

TravelMemory is a full-stack MERN application deployed on AWS using Terraform and Ansible. This repository automates infrastructure provisioning, application deployment, configuration management and security hardening.

The architecture separates the application and database tiers: React and Express run on a public EC2 instance behind Nginx, while MongoDB runs on a private EC2 instance with restricted network access.

### Key features

- Automated AWS infrastructure provisioning using Terraform.
- Repeatable application deployment using Ansible.
- Public and private subnet architecture with controlled network access.
- Nginx reverse proxy and React production hosting.
- Authenticated MongoDB connections and encrypted credential management.
- Systemd service management, host firewalls and SSH hardening.
- Deployment verification and integration testing.

The application source is obtained from the [TravelMemory upstream repository](https://github.com/UnpredictablePrashant/TravelMemory) during deployment.

![TravelMemory homepage](documentation/screenshots/22_travelmemory_homepage.png)

## 2. Architecture

```mermaid
flowchart TB
    Browser[User browser] -->|HTTP 80| IGW[Internet Gateway]
    Admin[Administrator: Terraform and Ansible] -->|SSH 22 from trusted IPv4| IGW
    Admin -->|AWS API| AWS[AWS control plane]
    subgraph VPC["VPC 10.0.0.0/16 — us-east-1, single AZ"]
        subgraph Public["Public subnet 10.0.1.0/24"]
            subgraph Web["Web EC2 — t3.medium"]
                SSH[SSH jump host]
                Nginx[Nginx port 80]
                React[React static production build]
                Express[Express / Node.js port 3001]
                Uploads[Encrypted EBS: uploaded images]
                Nginx -->|Static files| React
                Nginx -->|/api/ reverse proxy| Express
                Express --> Uploads
            end
            NAT[NAT Gateway + Elastic IP]
        end
        subgraph Private["Private subnet 10.0.2.0/24"]
            subgraph DB["Database EC2 — t3.small, no public IP"]
                DBSSH[SSH]
                Mongo[MongoDB port 27017]
                Data[Encrypted EBS: database files]
                Mongo --> Data
            end
        end
        Express -->|Authenticated MongoDB connection| Mongo
        SSH -.->|ProxyJump TCP 22| DBSSH
        DB -.->|Private default route| NAT
    end
    IGW --> Nginx
    IGW --> SSH
    NAT -.->|Outbound internet via public route| IGW
```

The public subnet routes internet traffic through the Internet Gateway. The private subnet uses the NAT Gateway for outbound package downloads and Systems Manager connectivity; it does not expose the database to unsolicited internet traffic. Both instances use separate IAM roles with `AmazonSSMManagedInstanceCore` and encrypted 20 GiB gp3 root volumes. IMDSv2 is required.

### Application interaction

```mermaid
sequenceDiagram
    participant B as Browser / React
    participant N as Nginx
    participant E as Express
    participant M as MongoDB
    B->>N: GET /
    N-->>B: React production files
    B->>N: GET /api/trip
    N->>E: GET /trip (localhost:3001)
    E->>M: Authenticated query (private IP:27017)
    M-->>E: Trip records
    E-->>N: JSON response
    N-->>B: JSON response
```

React uses the relative API base `/api`, so browser requests use the same origin as the frontend. Nginx strips the `/api/` prefix when proxying to Express. Express uses Mongoose to access MongoDB with a database-scoped application account. Image uploads are stored under `/var/lib/travelmemory/uploads` on the web instance; the database stores trip metadata and image references. Nginx also provides SPA route fallback, so refreshing a React route does not produce a server-side 404.

## 3. Technology stack

| Layer | Technology |
|---|---|
| Infrastructure | AWS VPC, EC2, NAT Gateway, Elastic IP, IAM, Systems Manager |
| Provisioning | Terraform 1.17.2 (tested), AWS provider 6.74.0 (locked) |
| Configuration | Ansible core 2.16.3 (tested), community.general 8.6.0 (requirements pin) |
| Operating system | Ubuntu 24.04 LTS, amd64 |
| Frontend | React production build |
| Backend | Node.js 24, Express, Mongoose |
| Database | MongoDB 8.0 |
| Web server | Nginx |
| Service management | systemd |
| Security | AWS security groups, UFW, SSH keys, Ansible Vault |

## 4. Repository structure

```text
travelmemory-devops/
├── README.md
├── .gitignore
├── terraform/
│   ├── .terraform.lock.hcl
│   ├── providers.tf
│   ├── variables.tf
│   ├── vpc.tf
│   ├── network.tf
│   ├── security_group.tf
│   ├── iam.tf
│   ├── ec2.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── ansible/
│   ├── ansible.cfg
│   ├── requirements.yml
│   ├── inventory.ini.example
│   ├── ssh_config.example
│   ├── mongodb.vault.yml.example
│   └── playbooks/
│       ├── mongodb.yml
│       ├── webserver.yml
│       ├── backend.yml
│       ├── frontend.yml
│       └── security.yml
└── documentation/
    └── screenshots/ (28 PNG files)
```

## 5. Deployment guide — from a fresh clone

The following instructions use the tested controller arrangement: Windows PowerShell for Terraform and AWS CLI, Ubuntu WSL for Ansible and SSH. A Linux controller can also be adapted, but the commands below are specifically for Windows/WSL. The reusable templates were added after the original deployment; a fresh-clone end-to-end run has not been performed.

### 5.1 Prerequisites

Install Git, AWS CLI v2, Terraform (configuration requires >= 1.6), WSL Ubuntu, Ansible core 2.16.3, OpenSSH and OpenSSL. Use an authorized AWS identity with permissions for the EC2/VPC/IAM resources, SSM parameter reads and IAM role passing required by Terraform. Do not put AWS credentials in this repository. Check AWS quotas, regional availability and costs before applying. EC2, NAT Gateway, public IPv4, EBS and data transfer can incur charges.

**PowerShell:**

```powershell
# Replace the URL with this repository’s GitHub clone URL.
cd $HOME
git clone <REPOSITORY_URL> travelmemory-devops
cd travelmemory-devops
aws configure
aws sts get-caller-identity
terraform version
wsl -l -v
```

Use the AWS credential configuration appropriate to your account (including SSO if required). The default deployment region is `us-east-1`.

### 5.2 Generate SSH credentials

**Ubuntu WSL:**

```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh
ssh-keygen -t ed25519 -f ~/.ssh/travelmemory_ed25519 -C travelmemory-ansible
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/travelmemory_ed25519
curl -4 -fsS https://checkip.amazonaws.com
```

Choose a passphrase and retain it securely. Do not overwrite an existing key without checking it. Keep the private key in WSL, not the Git repository.

**PowerShell (repository root):**

```powershell
New-Item -ItemType Directory -Force .\terraform\keys | Out-Null
wsl -d Ubuntu -- sh -c 'cat "$HOME/.ssh/travelmemory_ed25519.pub"' |
    Set-Content -Path .\terraform\keys\travelmemory.pub -Encoding ascii
cd terraform
Copy-Item terraform.tfvars.example terraform.tfvars
$publicIp = (Invoke-RestMethod https://checkip.amazonaws.com).Trim()
(Get-Content terraform.tfvars) -replace '203\.0\.113\.10/32', "$publicIp/32" |
    Set-Content terraform.tfvars -Encoding ascii
```

Ensure the allowed CIDR matches the public IPv4 used by WSL SSH. If the two environments use different egress addresses, set `allowed_ssh_cidr` to the WSL address with `/32`. The example address is a placeholder, not a usable administrator address. Keep the default x86 instance types unless adapting the AMI and package architecture.

### 5.3 Provision infrastructure

**PowerShell (terraform directory):**

```powershell
terraform init
terraform fmt -check
terraform validate
terraform plan "-out=deployment.tfplan"
```

Review the plan before applying. The original clean deployment planned 27 managed resources. Applying a saved plan does not ask for another approval.

```powershell
terraform apply "deployment.tfplan"
terraform output
$webId = terraform output -raw web_instance_id
$dbId = terraform output -raw database_instance_id
aws ec2 wait instance-status-ok --region us-east-1 --instance-ids $webId $dbId
aws ssm describe-instance-information --region us-east-1 --filters "Key=InstanceIds,Values=$webId,$dbId" --output table
```

Wait for both SSM agents to report Online. If you change the region in `terraform.tfvars`, use that region in all AWS CLI commands. Record the following outputs for Ansible:

```powershell
terraform output -raw web_public_ip
terraform output -raw web_private_ip
terraform output -raw database_private_ip
terraform output -raw application_url
```

Keep Terraform state and the actual variables file locally until destruction is verified. Never commit them.

### 5.4 Configure Ansible and SSH

**Ubuntu WSL:** Navigate to the cloned repository using its mounted Windows path, then enter `ansible/`. For example, a clone under `C:\Users\YOUR_USERNAME\travelmemory-devops` is under `/mnt/c/Users/YOUR_USERNAME/travelmemory-devops`.

```bash
cd /mnt/c/Users/YOUR_USERNAME/travelmemory-devops/ansible
export ANSIBLE_CONFIG="$PWD/ansible.cfg"
ansible --version
ansible-galaxy collection install -r requirements.yml
cp inventory.ini.example inventory.ini
cp ssh_config.example ~/.ssh/travelmemory_config
chmod 600 ~/.ssh/travelmemory_config
nano ~/.ssh/travelmemory_config
nano inventory.ini
```

Replace every placeholder in the two files:

| Placeholder | Value |
|---|---|
| `WEB_PUBLIC_IP` | Terraform `web_public_ip` |
| `WEB_PRIVATE_IP` | Terraform `web_private_ip` |
| `DATABASE_PRIVATE_IP` | Terraform `database_private_ip` |
| `YOUR_PUBLIC_IPV4/32` | Same administrator CIDR used by Terraform |

The SSH configuration uses the web instance as a jump host for the private database instance. The private key remains on the controller. Verify host fingerprints independently (for example, use authorized SSM Run Command to run `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` on each instance and compare the presented ED25519 fingerprint) before accepting new SSH host keys. Do not disable host key checking.

```bash
ssh -F ~/.ssh/travelmemory_config travelmemory-web 'whoami; hostname -I'
ssh -F ~/.ssh/travelmemory_config travelmemory-db 'whoami; hostname -I; curl -4 -fsS https://checkip.amazonaws.com'
ansible-inventory --graph
ansible all -m ping
ansible all -b -m command -a 'whoami'
```

Expected: both hosts respond with `pong`, privilege escalation returns `root`, and the private instance's outbound IP matches `nat_gateway_public_ip`. Explicitly exporting `ANSIBLE_CONFIG` avoids Ansible ignoring configuration in a world-writable WSL-mounted directory.

### 5.5 Create encrypted database credentials

**Ubuntu WSL (ansible directory):**

```bash
umask 077
mkdir -p ~/.config/travelmemory
chmod 700 ~/.config/travelmemory
ansible-vault create ~/.config/travelmemory/mongodb.vault.yml
```

Choose a Vault passphrase. In the editor, enter the two variables shown in `mongodb.vault.yml.example`, replacing both placeholders with distinct strong passwords. Generate each password using `openssl rand -hex 24` in a private terminal. Do not share or capture the passwords in screenshots. Save and exit; Ansible Vault encrypts the file. Keep the Vault passphrase separately and reuse the same database credentials for subsequent runs against the same database.

### 5.6 Execute the deployment playbooks

**Ubuntu WSL (ansible directory):**

```bash
export ANSIBLE_CONFIG="$PWD/ansible.cfg"
ssh-add -l
ansible-playbook playbooks/mongodb.yml --ask-vault-pass
ansible-playbook playbooks/webserver.yml
ansible-playbook playbooks/backend.yml --ask-vault-pass
ansible-playbook playbooks/frontend.yml
```

Stop if any playbook reports failed or unreachable hosts. Resolve errors before continuing. Use `--syntax-check` with the same Vault options if checking syntax before execution.

Before hardening, verify the current public IPv4 still matches both the Terraform SSH CIDR and inventory `admin_ssh_cidr`, confirm SSM is Online, and confirm the SSH agent has the correct identity. Then run:

```bash
ansible-playbook playbooks/security.yml
ansible all -m ping
```

The security playbook applies changes one host at a time, reconnects after firewall and SSH changes, and checks application health. If the administrator IP changes, update both AWS security group rules (through Terraform) and the host firewall using authorized SSM access as needed.

### 5.7 Verify the application

Open the current Terraform `application_url` in a browser. Replace `WEB_PUBLIC_IP` below with the current output.

```bash
WEB_IP=WEB_PUBLIC_IP
curl -fsS "http://$WEB_IP/api/health"
curl -fsS "http://$WEB_IP/api/trip"
curl -s -o /dev/null -w '%{http_code}\n' \
  -H 'Content-Type: application/json' -d '{}' "http://$WEB_IP/api/trip"
curl -s -o /dev/null -w '%{http_code}\n' "http://$WEB_IP/api/nonexistent"
curl --connect-timeout 5 "http://$WEB_IP:3001/health"
```

Expected health: `{"status":"ok","db":"connected"}`. Trip list returns JSON, invalid POST returns 400, nonexistent API route returns 404, and direct public port 3001 is blocked. Create a travel experience through the UI, upload a supported image, open its details and refresh. Verify the data remains after service restarts. Use only non-sensitive demonstration data because the application is served over HTTP.

## 6. Implementation report

### Terraform infrastructure

`providers.tf` defines the AWS provider and default project tags. `vpc.tf` creates the VPC and subnets in the same available AZ. `network.tf` provisions the Internet Gateway, NAT Gateway, EIP, route tables and associations. `security_group.tf` defines tier-specific traffic rules. `iam.tf` creates separate EC2 roles and profiles. `ec2.tf` resolves the official Ubuntu AMI through SSM, imports the SSH public key and provisions both servers. `outputs.tf` exposes infrastructure IDs and addresses for verification and configuration.

The original Terraform plan contained 27 managed resources and the apply successfully created the infrastructure. Both instances passed EC2 status checks and registered with Systems Manager.

### Ansible configuration and deployment

| Playbook | Implementation |
|---|---|
| `mongodb.yml` | Adds the MongoDB 8.0 repository, installs MongoDB, configures private/loopback binding and authorization, creates admin and application users, verifies authenticated writes and rejects unauthenticated reads. |
| `webserver.yml` | Installs Node.js 24 and npm via NodeSource, Git, build dependencies and Nginx; validates versions and HTTP availability. |
| `backend.yml` | Clones pinned source, installs production dependencies with npm ci, writes protected environment configuration, creates a non-login service account and systemd service, verifies database and API health. |
| `frontend.yml` | Installs frontend dependencies with npm ci, builds React using `/api`, configures Nginx static hosting and reverse proxy, verifies frontend routes and backend connectivity. |
| `security.yml` | Applies UFW and SSH restrictions, validates effective SSH configuration, reconnects and checks frontend, backend and database health. |

The backend uses `/etc/travelmemory/backend.env` (root-owned, mode 0600) with MongoDB URI, production mode, port, CORS origin and upload settings. The service runs as `travelmemory`, not root, with systemd restart-on-failure and filesystem restrictions. MongoDB and Nginx are enabled at boot. The application source revision and npm lockfiles reduce dependency drift; AMI and APT patch versions are not fully pinned.

## 7. Security implementation

| Control | Web instance | Database instance |
|---|---|---|
| AWS SG SSH TCP 22 | Administrator IPv4 /32 | Web security group only |
| AWS SG HTTP TCP 80 | Public IPv4 | Not allowed |
| AWS SG MongoDB TCP 27017 | Not allowed inbound | Web security group only |
| UFW inbound | SSH from administrator, HTTP | SSH and MongoDB from web private IP |
| Default UFW inbound/outbound | Deny / allow | Deny / allow |
| SSH | Key authentication, no root/password login | Same |
| Storage | Encrypted gp3 | Encrypted gp3 |
| IAM | Separate SSM role | Separate SSM role |

MongoDB binds to loopback and its private address, with authorization enabled. The application user has `readWrite` on the `travelmemory` database, rather than administrative access. Ansible Vault protects database passwords on the controller, and secret-bearing tasks use `no_log`. The backend is not publicly reachable on port 3001; Nginx is its public entry point. SSH forwarding required by ProxyJump is retained, while agent and X11 forwarding are disabled. The project uses IMDSv2 and does not store AWS access keys in the Terraform scripts.

## 8. Testing and results

The following results describe the original deployment, based on terminal verification and reported manual tests. They are not a claim that the final templates were deployed a second time.

| Test | Original result |
|---|---|
| Terraform validate and apply | Passed; 27 resources created |
| EC2 status checks and SSM registration | Both instances operational |
| SSH and Ansible ping via jump host | Passed |
| Private subnet outbound NAT connectivity | Passed |
| MongoDB authenticated write and unauthenticated rejection | Passed |
| MongoDB, webserver, backend and frontend repeated runs | No changes reported on second runs |
| Homepage and React route refresh | Passed |
| Create travel experience and upload image | Passed |
| Retrieve travel experience details | Passed |
| Independent MongoDB record check | Passed (reported) |
| Invalid POST and unknown API route | HTTP 400 and 404 respectively |
| Backend and MongoDB restart recovery | Passed (reported) |
| Trip and image persistence after service restart | Passed (reported) |
| Direct public backend port | Blocked |
| UFW, effective SSH settings and post-hardening health | Passed |

Security playbook idempotency was not separately tested. Application data persistence was tested across service restarts, not infrastructure destruction.

## 9. Screenshot evidence

All 28 screenshots were captured during the original implementation. The following evidence is organized by phase; click the linked filenames to inspect full-resolution images.

### Environment and provisioning

- [01 — Terraform version](documentation/screenshots/01_terraform_version.png)
- [02 — Ansible version](documentation/screenshots/02_ansible_version.png)
- [03 — Project structure](documentation/screenshots/03_project_structure.png)
- [04 — Terraform init](documentation/screenshots/04_terraform_init.png)
- [05 — Terraform validate](documentation/screenshots/05_terraform_validate.png)
- [06 — Ssh key generation](documentation/screenshots/06_ssh_key_generation.png)
- [07 — Network terraform plan](documentation/screenshots/07_network_terraform_plan.png)
- [08 — Final infrastructure plan](documentation/screenshots/08_final_infrastructure_plan.png)
- [09 — Terraform apply](documentation/screenshots/09_terraform_apply.png)
- [10 — Ec2 instances running](documentation/screenshots/10_ec2_instances_running.png)
- [11 — Ssm instances online](documentation/screenshots/11_ssm_instances_online.png)

![Terraform apply](documentation/screenshots/09_terraform_apply.png)

![Ec2 instances running](documentation/screenshots/10_ec2_instances_running.png)

### Connectivity and database

- [12 — Ssh private server nat verification](documentation/screenshots/12_ssh_private_server_nat_verification.png)
- [13 — Ansible ping success](documentation/screenshots/13_ansible_ping_success.png)
- [14 — Mongodb playbook success](documentation/screenshots/14_mongodb_playbook_success.png)
- [15 — Mongodb service verification](documentation/screenshots/15_mongodb_service_verification.png)
- [16 — Mongodb ansible idempotency](documentation/screenshots/16_mongodb_ansible_idempotency.png)

![Ansible ping success](documentation/screenshots/13_ansible_ping_success.png)

![Mongodb playbook success](documentation/screenshots/14_mongodb_playbook_success.png)

### Application deployment and integration

- [17 — Webserver playbook success](documentation/screenshots/17_webserver_playbook_success.png)
- [18 — Nginx public access](documentation/screenshots/18_nginx_public_access.png)
- [19 — Backend playbook success](documentation/screenshots/19_backend_playbook_success.png)
- [20 — Backend api verification](documentation/screenshots/20_backend_api_verification.png)
- [21 — Frontend playbook success](documentation/screenshots/21_frontend_playbook_success.png)
- [22 — Travelmemory homepage](documentation/screenshots/22_travelmemory_homepage.png)
- [23 — Frontend backend communication](documentation/screenshots/23_frontend_backend_communication.png)
- [24 — Travel experience creation](documentation/screenshots/24_travel_experience_creation.png)
- [25 — Travel experience details](documentation/screenshots/25_travel_experience_details.png)

![Frontend backend communication](documentation/screenshots/23_frontend_backend_communication.png)

![Travel experience creation](documentation/screenshots/24_travel_experience_creation.png)

![Travel experience details](documentation/screenshots/25_travel_experience_details.png)

### Security hardening

- [26 — Security hardening success](documentation/screenshots/26_security_hardening_success.png)
- [27 — Host firewall verification](documentation/screenshots/27_host_firewall_verification.png)
- [28 — Ssh hardening verification](documentation/screenshots/28_ssh_hardening_verification.png)

![Security hardening success](documentation/screenshots/26_security_hardening_success.png)

![Host firewall verification](documentation/screenshots/27_host_firewall_verification.png)

## 10. Troubleshooting

| Issue encountered | Resolution |
|---|---|
| PowerShell parsed the Terraform plan filename incorrectly | Quoted the entire `-out=...` argument. |
| Original SSH key passphrase was unavailable | Used authorized SSM access to install a replacement public key, updated Terraform's key pair and removed the old authorized key after verifying access. |
| Ansible ignored configuration in the mounted Windows directory | Explicitly set `ANSIBLE_CONFIG` to the repository configuration. |
| SSH reconnection failed during firewall hardening | Verified the current CIDR, restarted the local SSH agent, loaded the key and tested a fresh noninteractive SSH connection before rerunning. Both hosts then passed. |
| Frontend and backend need a consistent API origin | Built React with `/api` and configured Nginx to forward to the local Express service. |

Keep infrastructure provisioning separate from configuration management, retain Terraform state securely, verify connectivity before security changes and keep credentials outside version control.

## 11. Project highlights

This repository demonstrates infrastructure provisioning, configuration management, application integration and security hardening through a two-tier AWS deployment. The Terraform configuration and Ansible playbooks provide a reusable foundation for deploying the MERN stack, while the screenshots document the verified implementation.
