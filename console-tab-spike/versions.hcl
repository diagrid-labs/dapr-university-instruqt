# Pins for the Console tab spike (DEV-1031). Throwaway lab: it exists to answer three
# questions about `external_website`, not to teach anything.
#
# `dapr_runtime_version` is here only because the CURRENT module fails when it is empty.
# That is itself a finding: the real durable-agents lab must not pass it (spec 5.1), which
# is one of the things Part C (DEV-1033) has to change.

variable "dapr_runtime_version" {
  description = "Only present because dapr-sandbox 3.3.1 fails with an empty value. The real lab drops this."
  default     = "1.19.2"
}

variable "tracks_src_ref" {
  description = "university-labs commit. 55ee47e is the merge of PR #21, so durable-agents/ exists in it."
  default     = "55ee47eb36669c7f1745a871040d4e67cdbff4e3"
}

module "sandbox" {
  source  = "diagrid/dapr-sandbox"
  version = "3.3.1"

  variables = {
    dapr_runtime_version = variable.dapr_runtime_version
    demo_repo_ref        = variable.tracks_src_ref
    editor_folder        = "durable-agents"
    lab_startup_script   = file("scripts/lab-setup.sh")
  }
}
