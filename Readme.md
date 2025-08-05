# AWS EKS Cluster Automation with Terraform

This repository contains a fully automated workflow to provision a production-ready [Amazon EKS](https://aws.amazon.com/eks/) Kubernetes cluster using [Terraform](https://www.terraform.io/) with best practices for network security, access control, and developer onboarding.  
It includes easy post-apply automation and scripts for team-wide API endpoint access.

---

## 🚀 Features

- Automated provisioning of:
  - VPC with public/private subnets
  - EKS cluster with managed node groups
  - Security groups and tags
  - IAM users/roles and EKS access entries (the new “no aws-auth configmap” way)
  - OIDC provider setup (IRSA support)
- Post-apply automation script:
  - Updates EKS API endpoint access for all required public IPs
  - Grants `kubectl` access to users and teams
- Dynamic management of access–no manual YAML edits or permissions

---

## 📋 Prerequisites

- [AWS CLI](https://aws.amazon.com/cli/) configured (`aws configure`)
- [Terraform](https://www.terraform.io/downloads.html) v1.1.0 or newer
- Bash and common Unix utilities (`curl`, `nc`, etc.)
- IAM permissions to manage EKS, IAM, S3, and VPC

---

## 🔧 Usage

### 1. **Clone and Configure**

git clone https://github.com/your-org/eks-terraform-automation.git
cd eks-terraform-automation

text

### 2. **Edit Variables**

Open `variables.tf` or your project `.tfvars` and customize:

- Cluster name, region, Kubernetes version
- Public/private subnet CIDRs
- IAM users/roles, node group config

### 3. **(Optional) Update the Allowed Team IPs**

In `post_eks_setup.sh` (see below), update the `ALLOWED_IPS` array with your teammates' static public IPs, or rely on dynamic collection via `curl ifconfig.me` for your own session.

### 4. **Initialize and Apply Terraform**

terraform init
terraform apply

text

This will provision:
- VPC, subnets, security groups
- EKS cluster + node group(s)
- IAM roles/users
- OIDC provider for IRSA (if enabled)
- Initial access entries for cluster admin/users, if set in the module

### 5. **Run the Post-Apply Script for API and `kubectl` Access**

After cluster/state creation, run (or let Terraform null_resource trigger automatically):

chmod +x post_eks_setup.sh
./post_eks_setup.sh

text

**What this script does:**
- Collects your current public IP automatically
- Merges with any existing allowed team IPs
- Calls `aws eks update-cluster-config` to set all allowed CIDRs
- Grants your IAM user/role EKS access entry (admin or limited, as configured)
- Updates your kubeconfig
- Verifies network access

If the endpoint update is still `"InProgress"`, the script polls until it is `"Successful"`.

---

## ✨ `post_eks_setup.sh` Example

#!/bin/bash

export KUBE_CLUSTER="chandru-testing"
export AWS_REGION="us-east-1"

Add all fixed team member IPs here, one per line
ALLOWED_IPS=(
"125.20.202.234/32"
"14.194.140.178/32"

Add more as needed
)

Add your current dynamic public IP
MY_IP="$(curl -s ifconfig.me)/32"
ALLOWED_IPS+=("$MY_IP")

Join as CSV
PUBLIC_ACCESS_CIDRS=$(IFS=, ; echo "${ALLOWED_IPS[*]}")

ACCOUNT_ID=$(aws sts get-caller-identity --query 'Account' --output text)
IAM_USER="terraform-cloud"
PRINCIPAL_ARN="arn:aws:iam::${ACCOUNT_ID}:user/${IAM_USER}"

Update EKS endpoint
UPDATE_ID=$(aws eks update-cluster-config
--region "$AWS_REGION"
--name "$KUBE_CLUSTER"
--resources-vpc-config endpointPublicAccess=true,publicAccessCidrs="$PUBLIC_ACCESS_CIDRS",endpointPrivateAccess=true
--query "update.id" --output text)

Wait for endpoint update to finish
echo "Waiting for EKS endpoint update to complete (Update ID: $UPDATE_ID)..."
while :; do
STATUS=$(aws eks describe-update --name "$KUBE_CLUSTER" --region "$AWS_REGION" --update-id "$UPDATE_ID" --query "update.status" --output text)
echo "Current status: $STATUS"
[[ "$STATUS" == "Successful" ]] && break
[[ "$STATUS" == "Failed" ]] && { echo "Update failed!"; exit 1; }
sleep 10
done

EKS Access Entry logic (ignore error if already present)
aws eks create-access-entry --cluster-name "$KUBE_CLUSTER" --principal-arn "$PRINCIPAL_ARN" || true
aws eks associate-access-policy --cluster-name "$KUBE_CLUSTER" --principal-arn "$PRINCIPAL_ARN"
--policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy --access-scope '{"type": "cluster"}' || true

aws eks update-kubeconfig --region "$AWS_REGION" --name "$KUBE_CLUSTER"

export NO_PROXY=$NO_PROXY,eks.amazonaws.com,*.eks.amazonaws.com,.gr7.us-east-1.eks.amazonaws.com

echo "Current allowed IPs:"
for ip in "${ALLOWED_IPS[@]}"; do echo "$ip"; done

text

---

## 💡 Notes & Best Practices

- **All EKS endpoint access must be set at once:** If you want multiple users to have access, all their IPs must be listed every time.
- **OIDC/IRSA enabled:** If you use the Terraform AWS EKS module (`enable_irsa=true`), OIDC provider is created and output as part of the module (see outputs).
- **Node Groups:** Managed node groups are managed and tagged as per your EKS config.
- **Security:** Always restrict `publicAccessCidrs` to the minimum required IPs, not `0.0.0.0/0`.
- **Drift:** If manual changes are made to the EKS endpoint outside Terraform, future applies will update back to Terraform’s list.

---

## 🗒️ Troubleshooting

- **Timeouts:** If `kubectl` commands time out, ensure your IP is whitelisted and the endpoint update is `Successful`.
- **AccessDenied:** Make sure your IAM user/role has admin access via an EKS access entry.
- **OIDC Issues:** Use module outputs to get the correct OIDC provider URL for IRSA roles.
- **Networking:** Use `nc -vz <api-endpoint> 443` to troubleshoot connectivity to the EKS API.

---

## 📝 References

- [Terraform AWS EKS Module](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws/latest)
- [AWS EKS Access Entries Docs](https://docs.aws.amazon.com/eks/latest/userguide/access-entries.html)
- [Amazon EKS User Docs](https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html)

---

## 📢 Contributing

If you want to add more automations (like dynamic OIDC, DNS, logging, etc.), fork the repo and submit a PR!