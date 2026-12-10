variable "name" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "location" {
  type = string
}

variable "tenant_id" {
  type = string
}

variable "env_name" {
  type = string
}

variable "read_access_objects" {
  type = map(string)
}

variable "enable_rbac_authorization" {
  type    = bool
  default = false
}

variable "secrets" {
  type = map(string)
}

variable "tags" {

}

variable "allowed_subnet_ids" {
  type = list(any)
}

variable "allowed_ips" {

}

