# Production KMS Configuration

include "root" {
  path = find_in_parent_folders()
}

include "envcommon" {
  path   = "${dirname(find_in_parent_folders())}/_envcommon/kms.hcl"
  expose = true
}

# No additional inputs needed - all configured in envcommon
