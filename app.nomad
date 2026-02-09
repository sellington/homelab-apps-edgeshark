job "edgeshark" {
  datacenters = ["homelab"]
  type        = "service"

  group "app" {
    count = 1

    network {
      mode = "bridge"
      port "ghostwire" {
        to = 5000
      }
      port "web" {
        to = 5001
      }
    }

    # Task 1: Ghostwire (network discovery service)
    task "ghostwire" {
      driver = "docker"

      config {
        image = "ghcr.io/siemens/ghostwire:latest"
        ports = ["ghostwire"]
        args = [
          "--http=[::]:5000",
          "--brand=EdgeShark"
        ]

        # Privileged mode required for network and container inspection
        privileged = true

        # Host PID access required for container discovery
        pid_mode = "host"

        # Mount Docker socket and cgroup for container detection
        volumes = [
          "/var/run/docker.sock:/var/run/docker.sock:ro",
          "/sys/fs/cgroup:/sys/fs/cgroup:ro"
        ]
      }

      resources {
        cpu    = 500
        memory = 256
      }

      service {
        name = "ghostwire"
        port = "ghostwire"

        check {
          type     = "tcp"
          interval = "60s"
          timeout  = "15s"
        }
      }
    }

    # Task 2: Packetflix (EdgeShark web UI)
    task "packetflix" {
      driver = "docker"

      config {
        image = "ghcr.io/siemens/packetflix@sha256:6bed7a0d2a95e1fa9a94ef3e8202a72920282f4926635ea6099e56061e9a8d13"
        ports = ["web"]
        args = [
          "--port=5001",
          "--discovery-service=127.0.0.1",
          "--gw-port=5000",
          "--proxy-discovery"
        ]

        # Privileged mode required for packet capture
        privileged = true

        # Host PID access required for network namespace access
        pid_mode = "host"

        # Mount Docker socket for container discovery
        volumes = [
          "/var/run/docker.sock:/var/run/docker.sock:ro"
        ]
      }

      resources {
        cpu    = 500
        memory = 512
      }

      service {
        name = "edgeshark"
        port = "web"

        tags = [
          "traefik.enable=true",
          "traefik.http.routers.edgeshark.rule=Host(`shark.lab.sellingtron.com`)",
          "traefik.http.routers.edgeshark.entrypoints=websecure",
          "traefik.http.routers.edgeshark.tls.certresolver=letsencrypt"
        ]

        check {
          type     = "tcp"
          interval = "60s"
          timeout  = "15s"
        }
      }
    }
  }
}
