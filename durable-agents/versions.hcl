# Single source of truth for the durable-agents lab pins. Keep each pin a plain
# `variable "<name>" { default = "<value>" }` block: tools/track-tester/ci/read_pin.py reads them.
# The sandbox toolchain pins live in modules/dapr-sandbox/versions.hcl.
#
# There is deliberately NO dapr_runtime_version here. This lab runs no local Dapr: the workflow
# backend is the managed one that comes with the learner's own Diagrid project, there is no
# `dapr init`, no sidecar and no Redis. test_prewarm_runtime_pin_matches_lab_runtime_pin in
# tools/track-tester/ci/tests/test_read_pin.py skips labs in diagrid mode for exactly this reason.

variable "tracks_src_ref" {
  description = "Commit of diagrid-labs/university-labs that the lab checks out after cloning. f5af912 is the merge of PR #23, which added the uvicorn access-log filter that drops Diagrid's GET / probe line; the assignments describe a log without those 404s. It carries PR #22 before it, which moved the six demos to gpt-4.1-mini because the OpenAI project behind CI has no access to gpt-4o-mini."
  default     = "f5af912ac72f1c0b4ead31c51cfd1ecc4f0b6fc1"
}

# The OpenAI key the six demo apps call gpt-4.1-mini with. It is the Instruqt team secret
# OPENAI_API_KEY (Building blocks > Secrets), the same one dapr-agents and the 1.0 agent
# tracks use; nothing new has to be created. The value is never in this source: it is
# resolved at session start and rendered into scripts/lab-setup.sh by template_file below.
#
# This is why it is not the module's lab_environment input -- that value would be committed
# here, in a public repository. It is also why lab-setup.sh cannot read the key from the VM
# environment: an Instruqt secret is an HCL value, not something the platform exports into
# the sandbox.
resource "secret" "openai_api_key" {
  reference = "OPENAI_API_KEY"
}

# Shared sandbox module, published as diagrid/dapr-sandbox (source: ../modules/dapr-sandbox).
# `instruqt lab validate` cannot resolve registry sources, so validate through
# tools/track-tester/ci/validate-lab.sh, which swaps in a local copy of the module.
#
# mode = "diagrid" is what makes this lab possible. In that mode the module's shared setup skips
# the Docker wait, the Dapr Dev Dashboard and `dapr init`, and does not require
# dapr_runtime_version -- none of which this lab has anything to do with. It still does
# everything else: DNS, the demo clone at the pinned ref, and the Editor on port 8888. It also
# sets DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK=true, without which `diagrid dev run` refuses to
# start on a VM whose shell is root (DEV-1032).
#
# 3.4.0 is the first version with mode, the Diagrid CLI in the image (dapr-sandbox-9:v1) and a
# warmed uv cache for the six durable-agents app folders. 3.3.0 is published but broken: its
# image has no sandbox-setup.sh, so never pin it.
# Publish the module version in Instruqt (Building blocks > Modules > Publish version) BEFORE
# merging a change to `version` here. Every push syncs the lab and resolves this exact version; a
# push that pins a not-yet-published version leaves the lab on "failed to read hcl files: ...
# version X of diagrid/dapr-sandbox is not published: not found" until the next push.
module "sandbox" {
  source  = "diagrid/dapr-sandbox"
  version = "3.4.0"

  variables = {
    mode          = "diagrid"
    demo_repo_ref = variable.tracks_src_ref
    editor_folder = "durable-agents"
    lab_startup_script = template_file("scripts/lab-setup.sh", {
      OPENAI_API_KEY = resource.secret.openai_api_key.value
    })
  }
}
