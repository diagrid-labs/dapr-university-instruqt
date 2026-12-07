# Single source of truth for the dapr-workflows-actors lab pins. Keep each pin a plain
# `variable "<name>" { default = "<value>" }` block: tools/track-tester/ci/read_pin.py reads them.
# The sandbox toolchain pins live in modules/dapr-sandbox/versions.hcl.

variable "dapr_runtime_version" {
  description = "Dapr runtime the lab initialises (dapr init --runtime-version). Must equal prewarm_dapr_runtime_version in modules/dapr-sandbox/versions.hcl."
  default     = "1.19.2"
}

variable "tracks_src_ref" {
  description = "Commit of diagrid-labs/university-labs that the lab checks out after cloning."
  default     = "df1e2c810246dde9e615db2269d03feda97fef5d"
}

# Shared sandbox module, published as diagrid/dapr-sandbox (source: ../modules/dapr-sandbox).
# `instruqt lab validate` cannot resolve registry sources, so validate through
# tools/track-tester/ci/validate-lab.sh, which swaps in a local copy of the module.
# The module's shared setup (sandbox-setup.sh in the image: Docker/DNS wait, demo clone, Editor,
# Dapr Dev Dashboard, dapr init) runs first. The lab script is lab-setup.sh (starts the demo pre-build
# in the background); the module inlines it into the VM startup script because the lab's files
# are not on the VM. The demos need no service of their own: actor and workflow state live in the
# Redis container that `dapr init` starts, and reminders in its Scheduler container.
# 3.3.1 has Dapr Dev Dashboard 0.0.32, the first version with Actor pages for every SDK the demos use
# (including .NET Dapr.Actors.Next) and the workflow "Waiting on" field. No module bump for this lab.
# 3.3.0 is published but broken: its image has no
# sandbox-setup.sh, so never pin it.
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
    editor_folder        = "workflows-actors"
    lab_startup_script   = file("scripts/lab-setup.sh")
  }
}
