variable "name_prefix" {
  type    = string
  default = "rbaclab"
}

variable "pool" {
  type    = string
  default = "default"
}

variable "bridge" {
  type    = string
  default = "br0"
}

variable "base_image_path" {
  type = string
}

variable "ssh_pubkey" {
  type = string
}

variable "domain" {
  type    = string
  default = "lab.local"
}

variable "gateway" {
  type    = string
  default = "192.168.100.1"
}

variable "net_prefix" {
  type    = number
  default = 24
}
