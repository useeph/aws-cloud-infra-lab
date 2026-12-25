terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Local state by default so the lab works with zero bootstrap. To use a
  # remote backend, copy backend.tf.example to backend.tf and fill it in.
}
