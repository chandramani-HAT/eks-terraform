terraform {

  cloud {

    organization = "testing-new-terraform-cloud"

    workspaces {
      name = "eks-testing-terraform"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}
