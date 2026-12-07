# The resource under test. Everything else here exists only to give it a lab to live in.
resource "external_website" "console" {
  url = "https://catalyst.diagrid.io"

  # Q1 answered 2026-12-07: NO, it cannot be framed. catalyst.diagrid.io 301s to
  # catalyst.r1.diagrid.io, whose CSP ends `frame-ancestors 'self'` -- so every origin
  # but the Console's own is refused, and the tab showed "refused to connect".
  # There is no X-Frame-Options header; the CSP directive is what blocks it.
  open_in_new_window = true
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
