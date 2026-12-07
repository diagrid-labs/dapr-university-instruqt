# Pins for the dev-run spike (DEV-1032). Throwaway lab: it exists to prove that
# `diagrid dev run` establishes a local app connection from inside a sandbox VM.
#
# dapr_runtime_version is here only because dapr-sandbox 3.3.1 fails when it is empty.
# This lab runs no Dapr. Same finding as the DEV-1031 spike; it is one of the things
# Part C (DEV-1033) has to change.

variable "dapr_runtime_version" {
  description = "Only present because dapr-sandbox 3.3.1 fails with an empty value. Nothing here uses Dapr."
  default     = "1.19.2"
}

variable "tracks_src_ref" {
  description = "university-labs commit. 55ee47e is the merge of PR #21, so durable-agents/ and its six demos exist in it."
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

    # Not a credential -- learners may read lab_environment, and this is a public Dapr
    # flag. Sandbox VMs run as root and `diagrid dev run` refuses to build a tunnel
    # listener as UID 0; see scripts/lab-setup.sh. This sets it on the VM resource. The
    # probe says whether a terminal attached to that VM inherits it, which is the one
    # thing a Part C module change would need to know.
    #
    # OPENAI_API_KEY is a PLACEHOLDER here and only because this spike needs no real
    # key -- the READY line costs no OpenAI call. A real key must never go in
    # lab_environment: learners can read it. Part B has to find another route.
    lab_environment = {
      DAPR_UNSAFE_SKIP_CONTAINER_UID_GID_CHECK = "true"
      OPENAI_API_KEY                           = "sk-placeholder-not-a-real-key"
      LAB_PROBE_VM_ENV                         = "1"
    }
  }
}
