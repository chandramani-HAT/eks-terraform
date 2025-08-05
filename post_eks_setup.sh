#!/bin/bash

export KUBE_CLUSTER="chandru-testing"
export AWS_REGION="us-east-1"

# Each team member adds their own IP/32 to this list, one per line
ALLOWED_IPS=(
  "125.20.202.234/32"
  "14.194.140.178/32"
  # Add more IPs here as needed
)

# Add your current dynamic public IP as well
MY_IP=$(curl -s ifconfig.me)/32
ALLOWED_IPS+=("$MY_IP")

# Join all IPs (array to CSV)
PUBLIC_ACCESS_CIDRS=$(IFS=, ; echo "${ALLOWED_IPS[*]}")

ACCOUNT_ID=$(aws sts get-caller-identity --query 'Account' --output text)
IAM_USER="terraform-cloud"
PRINCIPAL_ARN="arn:aws:iam::${ACCOUNT_ID}:user/${IAM_USER}"

# Update EKS endpoint with ALL allowed IPs
aws eks update-cluster-config \
  --region "$AWS_REGION" \
  --name "$KUBE_CLUSTER" \
  --resources-vpc-config endpointPublicAccess=true,publicAccessCidrs="$PUBLIC_ACCESS_CIDRS",endpointPrivateAccess=true

# EKS Access Entry logic (as before)
aws eks create-access-entry \
  --cluster-name "$KUBE_CLUSTER" \
  --principal-arn "$PRINCIPAL_ARN" || true

aws eks associate-access-policy \
  --cluster-name "$KUBE_CLUSTER" \
  --principal-arn "$PRINCIPAL_ARN" \
  --policy-arn arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy \
  --access-scope '{"type": "cluster"}' || true

export NO_PROXY=$NO_PROXY,eks.amazonaws.com,*.eks.amazonaws.com,.gr7.us-east-1.eks.amazonaws.com

echo "Current allowed IPs:"
for ip in "${ALLOWED_IPS[@]}"; do echo "$ip"; done

aws eks update-kubeconfig --region "$AWS_REGION" --name "$KUBE_CLUSTER"