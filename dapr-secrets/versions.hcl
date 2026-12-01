# Single source of truth for the dapr-secrets lab pins. Keep each pin a plain
# `variable "<name>" { default = "<value>" }` block: tools/track-tester/ci/read_pin.py reads them.
# The sandbox toolchain pins live in modules/dapr-sandbox/versions.hcl.

variable "dapr_runtime_version" {
  description = "Dapr runtime the lab initialises (dapr init --runtime-version). Must equal prewarm_dapr_runtime_version in modules/dapr-sandbox/versions.hcl."
  default     = "1.19.2"
}

variable "tracks_src_ref" {
  description = "Commit of diagrid-labs/university-labs that the lab checks out after cloning."
  default     = "37fccac6583f4d5b1854002a234b5d25e4f3f9e8"
}

# Shared sandbox module, published as diagrid/dapr-sandbox (source: ../modules/dapr-sandbox).
# `instruqt lab validate` cannot resolve registry sources, so validate through
# tools/track-tester/ci/validate-lab.sh, which swaps in a local copy of the module.
# The module's shared setup (sandbox-setup.sh in the image: Docker/DNS wait, demo clone, Editor,
# Dev Dashboard, dapr init) runs first. The lab script is seed-vault.sh (defines seed_vault)
# followed by lab-setup.sh (calls it); the module inlines it into the VM startup script after the
# shared setup because the lab's files are not on the VM.
# 2.0.0 is breaking against 1.x: new required inputs (dapr_runtime_version, demo_repo_ref,
# editor_folder) and a new image (jq, RabbitMQ image, pubsub caches).
# 3.2.0 pre-pulls Dapr runtime 1.19.2. Rolled back from 3.3.0 (Dev Dashboard 0.0.32): sandboxes on
# 3.3.0 do not start (startup_script exits with code 1). Move back to 3.3.0 once that is fixed.
# Publish a new module version in Instruqt (Building blocks > Modules > Publish version) BEFORE
# merging a change to `version` here. Every push syncs the lab and resolves this exact version; a
# push that pins a not-yet-published version leaves the lab on "failed to read hcl files: ...
# version X of diagrid/dapr-sandbox is not published: not found" until the next push.
module "sandbox" {
  source  = "diagrid/dapr-sandbox"
  version = "3.2.0"

  variables = {
    dapr_runtime_version = variable.dapr_runtime_version
    demo_repo_ref        = variable.tracks_src_ref
    editor_folder        = "secrets"
    lab_startup_script   = "${file("scripts/seed-vault.sh")}\n${file("scripts/lab-setup.sh")}"
  }
}
