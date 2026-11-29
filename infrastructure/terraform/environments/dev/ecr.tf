module "ecr" {
  source = "../../modules/ecr"

  backend_repository_name       = "${local.name_prefix}-backend"
  frontend_repository_name      = "${local.name_prefix}-frontend"
  image_tag_mutability          = var.ecr_image_tag_mutability
  keep_tagged_image_count       = var.ecr_keep_tagged_image_count
  untagged_image_retention_days = var.ecr_untagged_image_retention_days
  common_tags                   = local.common_tags
}
