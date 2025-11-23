# Configure Terraform Azure provider
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
  }
}

# Use Azure CLI authentication
provider "azurerm" {
  features {}
}

# Create Resource Group for VM2
resource "azurerm_resource_group" "rg" {
  name     = "rg-3104-vm2"
  location = "Canada East"
}

# Create Virtual Network for VM2
resource "azurerm_virtual_network" "vnet" {
  name                = "vnet-3104-vm2"
  address_space       = ["10.1.0.0/16"]
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
}

# Create Subnet for VM2
resource "azurerm_subnet" "subnet" {
  name                 = "subnet-3104-vm2"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.1.1.0/24"]
}

# Create Network Security Group for VM2 (opens ports 22 and 9000)
resource "azurerm_network_security_group" "nsg" {
  name                = "nsg-3104-vm2"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  # Allow SSH (port 22)
  security_rule {
    name                       = "SSH"
    priority                   = 300
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Allow SonarQube (port 9000)
  security_rule {
    name                       = "SonarQube-9000"
    priority                   = 310
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "9000"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Create Public IP for VM2
resource "azurerm_public_ip" "pip" {
  name                = "pip-3104-vm2"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Create Network Interface for VM2
resource "azurerm_network_interface" "nic" {
  name                = "nic-3104-vm2"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = azurerm_subnet.subnet.id
    public_ip_address_id          = azurerm_public_ip.pip.id
    private_ip_address_allocation = "Dynamic"
  }
}

# Attach NSG to NIC for VM2
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

# Create Ubuntu Linux VM for VM2 with cloud-init
resource "azurerm_linux_virtual_machine" "vm" {
  name                = "tf-3104-vm2"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  size = "Standard_B2s"
  admin_username      = "nez"

  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  # SSH public key for login (use your .pub created from pem)
  admin_ssh_key {
    username   = "nez"
    public_key = file("/Users/nezihetekin/Desktop/gbc-term5/3104-devops/assignment2/3104-vm_key.pub")
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  # Ubuntu 22.04 LTS (Jammy)
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  # Cloud-init script to install Java, PostgreSQL, and SonarQube
  custom_data = filebase64("cloud-init-vm2.yaml")
}

# Output the VM2 public IP
output "vm2_public_ip" {
  value = azurerm_public_ip.pip.ip_address
}
