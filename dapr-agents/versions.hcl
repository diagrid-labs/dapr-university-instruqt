# Single source of truth for the dapr-agents lab pins. Keep each pin a plain
# `variable "<name>" { default = "<value>" }` block: tools/track-tester/ci/read_pin.py reads them.
# The sandbox toolchain pins live in modules/dapr-sandbox/versions.hcl.

variable "dapr_runtime_version" {
  description = "Dapr runtime the lab initialises (dapr init --runtime-version). Must equal prewarm_dapr_runtime_version in modules/dapr-sandbox/versions.hcl."
  default     = "1.19.2"
}

# TEMPORARY: this is the head of diagrid-labs/university-labs PR #19 (branch dev-1001-agents-demos),
# which is not merged yet. Replace it with the merge commit SHA of that PR before this lab merges.
variable "tracks_src_ref" {
  description = "Commit of diagrid-labs/university-labs that the lab checks out after cloning."
  default     = "b2d033f45f203bf4f4eb89ebfdb4af7d641c8860"
}

# The OpenAI key for the demos. It is the Instruqt team secret OPENAI_API_KEY (Building blocks >
# Secrets; the 1.0 track used the same one). The value is never in this source: it is resolved at
# session start and rendered into scripts/lab-setup.sh, which writes it to secrets.json. A missing
# team secret fails the session.
resource "secret" "openai_api_key" {
  reference = "OPENAI_API_KEY"
}

# Shared sandbox module, published as diagrid/dapr-sandbox (source: ../modules/dapr-sandbox).
# `instruqt lab validate` cannot resolve registry sources, so validate through
# tools/track-tester/ci/validate-lab.sh, which swaps in a local copy of the module.
# The module's shared setup (sandbox-setup.sh in the image: Docker/DNS wait, demo clone, Editor,
# Dev Dashboard, dapr init) runs first. The lab script is lab-setup.sh (writes secrets.json, starts
# the demo pre-build in the background); the module inlines it into the VM startup script because
# the lab's files are not on the VM. `template_file` renders the {{OPENAI_API_KEY}} placeholder in it.
# The demos need no service of their own: state, pub/sub and workflows live in the Redis container
# that `dapr init` starts.
# 3.2.0 pre-pulls Dapr runtime 1.19.2; 3.3.1 has Dev Dashboard 0.0.32 (image dapr-sandbox-8:v1).
# 3.3.0 is published but broken: its image has no sandbox-setup.sh, so never pin it.
# Publish the module version in Instruqt (Building blocks > Modules > Publish version) BEFORE
# merging a change to `version` here. Every push syncs the lab and resolves this exact version; a
# push that pins a not-yet-published version leaves the lab on "failed to read hcl files: ...
# version X of diagrid/dapr-sandbox is not published: not found" until the next push.
module "sandbox" {
  source  = "diagrid/dapr-sandbox"
  version = "3.3.1"

  variables = {
    dapr_runtime_version = variable.dapr_runtime_version
    demo_repo_ref        = variable.tracks_src_ref
    editor_folder        = "agents/python"
    lab_startup_script = template_file("scripts/lab-setup.sh", {
      OPENAI_API_KEY = resource.secret.openai_api_key.value
    })
  }
}
