# The lab network. Not optional, and no other lab in this repo declares one: the Diagrid Console
# tab below is a virtual browser, which runs in a container, and a container with no lab network
# fails the whole lab at launch with
#   Error: unable to create resource "resource.virtual_browser.console":
#   virtual browser container has no assigned address
# Settled by the DEV-1031 spike. The subnet follows the convention in
# modules/dapr-sandbox/README.md, which keeps one /24 per Diagrid-mode lab; add a row there when
# a second one appears.
resource "network" "main" {
  subnet = "10.42.0.0/24"
}

# The Diagrid Console tab. This lab has no local Dapr to inspect, so the Console takes the place
# the Dapr Dev Dashboard holds in the other tracks: it is where a learner sees the agent, its
# executions and the step graph of a run.
#
# `virtual_browser`, not `external_website`. The UI calls this tab type "Web Browser" and it runs
# a real browser in a container. An external_website embeds an iframe, and the Console's CSP ends
# `frame-ancestors 'self'`, so the learner's browser refuses to render it -- the tab shows
# "catalyst.r1.diagrid.io refused to connect" and nothing else. Measured in DEV-1031, which also
# confirmed that signing in works inside this tab and that Ctrl+V pastes into it.
#
# catalyst.diagrid.io redirects to the learner's region (for example catalyst.r1.diagrid.io), so
# the unregioned host is the right one to open on.
resource "virtual_browser" "console" {
  url      = "https://catalyst.diagrid.io"
  home_url = "https://catalyst.diagrid.io"
}

# The Editor tab: code-server (VS Code in the browser) that the dapr-sandbox module runs on the VM
# on port 8888, opened on the demo folder. The built-in `editor` resource showed no files for a VM
# target.
resource "service" "editor" {
  target = module.sandbox.output.vm
  port   = 8888
  scheme = "http"
  path   = "/"
}

# Both terminals open on the track root rather than a framework folder: the learner picks their
# framework on page 1, and every page's commands are anchored from here. The learner never runs
# `dapr` in this track, so this terminal is the Diagrid CLI, not the Dapr CLI.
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
