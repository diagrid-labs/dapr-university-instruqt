# The virtual browser needs a lab network or the container starts without an address.
# Settled by the DEV-1031 spike.
resource "network" "main" {
  subnet = "10.42.0.0/24"
}

# The Console, used here for one thing: completing the `diagrid login --no-browser`
# device code. DEV-1031 proved it renders, that login works and that Ctrl+V works.
resource "virtual_browser" "console" {
  url      = "https://catalyst.diagrid.io"
  home_url = "https://catalyst.diagrid.io"
}

resource "terminal" "diagrid_cli" {
  target            = module.sandbox.output.vm
  shell             = "/bin/bash"
  working_directory = "/root/university-labs/durable-agents"
}

resource "terminal" "curl" {
  target            = module.sandbox.output.vm
  shell             = "/bin/bash"
  working_directory = "/root/university-labs/durable-agents"
}
