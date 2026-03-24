variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
  default = "exinta-tria-frontend-rg"
}

variable "location" {
  description = "Azure region for resources"
  type        = string
  default     = "East US2"
}

variable "app_name" {
  description = "Name of the static web app"
  type        = string
  default = "FIXR"
}

variable "sku_tier" {
  description = "SKU for the static web app (Free or Standard)"
  type        = string
  default     = "Free"
}

variable "sku_size" {
  description = "Size for the static web app SKU (Free or Standard)"
  type        = string
  default     = "Free"
}


variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = { Environment = "dev"
  project = "FIXR" }
}