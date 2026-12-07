# The resource under test.
#
# NOT `external_website`: that embeds the page in an iframe in the learner's own browser,
# and catalyst.diagrid.io 301s to catalyst.r1.diagrid.io, whose CSP ends
# `frame-ancestors 'self'`. The browser refuses the frame and the tab shows
# "refused to connect". No Instruqt-side setting defeats that, because the learner's
# browser enforces it. Measured 2026-12-07.
#
# `virtual_browser` runs an actual browser instance instead, so the Console is loaded as a
# top-level page and the CSP never applies. The docs put it plainly: "Unlike an External
# Website tab, which embeds a page in an iframe, the Web Browser tab runs an actual browser
# instance for users to interact with, so it works with sites that block iframe embedding
# and supports interactions an iframe can't, such as copy and paste."
#
# That copy-and-paste clause matters for the real track: page 1 has the learner run
# `diagrid login --no-browser` and paste a device code into the Console.
# The virtual browser runs in a container, and the first attempt failed with
# `virtual browser container has no assigned address`. The container reference says
# "A container with no `network` block does not join any lab network", and labs created in
# the UI start with a network named `main` that containers attach to by default -- this
# lab, built from HCL with only a module-provided VM, had no network at all.
#
# `virtual_browser` has no `network` attribute to point at one, so this declares the
# conventional `main` and relies on the same default attachment. 10.42.0.0/24 is picked to
# stay clear of the VM's own networking; nothing else in this lab uses a subnet.
resource "network" "main" {
  subnet = "10.42.0.0/24"
}

resource "virtual_browser" "console" {
  url = "https://catalyst.diagrid.io"

  # The home button returns to the Console rather than to wherever they navigated.
  home_url = "https://catalyst.diagrid.io"
}

# The Editor, so the spike also exercises the real lab's two-tabs-in-one-panel layout
# rather than testing the Console tab in isolation.
resource "service" "editor" {
  target = module.sandbox.output.vm
  port   = 8888
  scheme = "http"
  path   = "/"
}

resource "terminal" "shell" {
  target            = module.sandbox.output.vm
  shell             = "/bin/bash"
  working_directory = "/root/university-labs/durable-agents"
}
