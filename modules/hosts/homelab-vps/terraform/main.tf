resource "hcloud_ssh_key" "homelab_vps" {
  for_each = { for idx, key in var.authorized_keys : tostring(idx) => key }

  name       = "${var.label}-${each.key}"
  public_key = each.value
}

resource "hcloud_firewall" "homelab_vps" {
  name = "${var.label}-fw"

  rule {
    description = "ssh"
    direction   = "in"
    protocol    = "tcp"
    port        = "22"
    source_ips  = concat(var.ssh_allow_list_ipv4, var.ssh_allow_list_ipv6)
  }

  rule {
    description = "http"
    direction   = "in"
    protocol    = "tcp"
    port        = "80"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "https"
    direction   = "in"
    protocol    = "tcp"
    port        = "443"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "k3s-api"
    direction   = "in"
    protocol    = "tcp"
    port        = "6443"
    source_ips  = concat(var.ssh_allow_list_ipv4, var.ssh_allow_list_ipv6)
  }

  rule {
    description = "wireguard"
    direction   = "in"
    protocol    = "udp"
    port        = "51820"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }

  rule {
    description = "tailscale"
    direction   = "in"
    protocol    = "udp"
    port        = "41641"
    source_ips  = ["0.0.0.0/0", "::/0"]
  }
}

resource "hcloud_server" "homelab_vps" {
  name        = var.label
  server_type = var.server_type
  image       = var.image
  location    = var.location

  ssh_keys     = [for k in hcloud_ssh_key.homelab_vps : k.id]
  firewall_ids = [hcloud_firewall.homelab_vps.id]

  public_net {
    ipv4_enabled = true
    ipv6_enabled = true
  }

  lifecycle {
    # ssh_keys is write-once: Hetzner never reports it back on read/import, so
    # after importing an existing server, tofu sees the computed list as a new
    # value on a ForceNew attribute and wants to destroy+recreate the server
    # to "fix" it. Ignore it - it can't be changed post-creation anyway.
    ignore_changes = [ssh_keys]
  }
}

resource "hcloud_volume" "nix" {
  name     = "${var.label}-nix"
  size     = var.nix_volume_size
  location = var.location
  # Unformatted - disko owns partitioning/formatting on the NixOS side.
  format = null
}

resource "hcloud_volume_attachment" "nix" {
  volume_id = hcloud_volume.nix.id
  server_id = hcloud_server.homelab_vps.id
  automount = false
}

resource "hcloud_volume" "bulk" {
  name     = "${var.label}-bulk"
  size     = var.bulk_volume_size
  location = var.location
  format   = null
}

resource "hcloud_volume_attachment" "bulk" {
  volume_id = hcloud_volume.bulk.id
  server_id = hcloud_server.homelab_vps.id
  automount = false
}
