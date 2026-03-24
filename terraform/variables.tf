variable "resource_group_name" {
  type        = string
  description = "Resource group name"
    default     ="exinta-tria-frontend-rg"
}

variable "location" {
  type        = string
  default     = "East US2"
}

variable "app_name" {
  type = string
  default = "FIXR"
}

variable "sku_tier" {
  type    = string
  default = "Free"
}

variable "sku_size" {
  type    = string
  default = "Free"
}

variable "subscription_id" {
  type    = string
  
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = { Environment = "dev"
  project = "FIXR" }
}
