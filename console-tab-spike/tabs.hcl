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
