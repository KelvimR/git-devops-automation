##########################################################
# DATA SOURCE
##########################################################

# Consulta um Resource Group que já existe no Azure.
data "azurerm_resource_group" "rg" {
  name = var.resource_group_name
}

##########################################################
# PUBLIC IP
##########################################################

# Cria um endereço IP público para a máquina virtual.
resource "azurerm_public_ip" "public_ip" {
  name                = "devops-public-ip"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.rg.name

  # Public IP Standard precisa ser Static.
  allocation_method = "Static"
  sku               = "Standard"
}

##########################################################
# VIRTUAL NETWORK
##########################################################

# Cria a rede virtual.
resource "azurerm_virtual_network" "vnet" {
  name                = "devops-vnet"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.rg.name

  address_space = ["10.0.0.0/16"]
}

##########################################################
# SUBNET
##########################################################

# Cria uma subnet dentro da Virtual Network.
resource "azurerm_subnet" "subnet" {
  name                 = "devops-subnet"
  resource_group_name  = data.azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name

  address_prefixes = ["10.0.2.0/24"]
}

##########################################################
# NETWORK SECURITY GROUP
##########################################################

# Cria o grupo de segurança de rede.
resource "azurerm_network_security_group" "nsg" {
  name                = "devops-nsg"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.rg.name

  # Permite conexão SSH na porta 22.
  security_rule {
    name                       = "Allow-SSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

##########################################################
# NETWORK INTERFACE
##########################################################

# Cria a interface de rede da máquina virtual.
resource "azurerm_network_interface" "nic" {
  name                = "devops-nic"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.rg.name

  ip_configuration {
    name      = "internal"
    subnet_id = azurerm_subnet.subnet.id

    # O Azure escolherá automaticamente um IP privado
    # disponível dentro da subnet 10.0.2.0/24.
    private_ip_address_allocation = "Dynamic"

    # Associa o Public IP criado anteriormente à interface.
    public_ip_address_id = azurerm_public_ip.public_ip.id
  }
}

##########################################################
# NSG ASSOCIATION
##########################################################

# Associa o Network Security Group à interface de rede.
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

##########################################################
# LINUX VIRTUAL MACHINE
##########################################################

# Cria uma máquina virtual Linux.
resource "azurerm_linux_virtual_machine" "vm" {
  name                = "devops-vm"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.rg.name
  size                = "Standard_D2s_v5"

  admin_username = var.admin_username
  admin_password = var.admin_password

  # Permite autenticação por senha.
  disable_password_authentication = false

  # Associa a interface de rede à máquina virtual.
  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-focal"
    sku       = "20_04-lts"
    version   = "latest"
  }
}
