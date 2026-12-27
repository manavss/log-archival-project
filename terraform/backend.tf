terraform {
  backend "s3" {
    bucket       = "log-archival-tfstate-2026"
    key          = "log-archival/terraform.tfstate"
    region       = "ap-south-1"
    use_lockfile = true

    assume_role = {
      role_arn = "arn:aws:iam::076256026470:role/LabAdminRole"
    }
  }
}
