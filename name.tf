## Names follow Documentation/Standards/AWS-Naming-and-Tagging-Suffixes.md: <env>-<userDefinedString>-<suffix>
## (eip for an Elastic IP, already in the standard), letters, digits and hyphens, case kept.
## aws_eip has no name argument: the name is its Name tag, a value of at most 256 characters with no begin/end rule.
## The base is capped at 252 so that "<base>-eip" fits 256. The association and the reverse DNS record have no name and no tags:
## nothing is derived for them, so there is nothing to truncate.
locals {
  name-regex     = "/[^0-9A-Za-z-]/"
  env-compliant  = replace(var.env, local.name-regex, "")
  name-compliant = replace(var.userDefinedString, local.name-regex, "")

  # Truncate, then trim: the cut (or an empty env) can leave a leading/trailing hyphen.
  base-name-auto = trim(substr("${local.env-compliant}-${local.name-compliant}", 0, 252), "-")

  eip-name-custom = trim(substr(replace(try(var.eip.name, null) != null ? var.eip.name : "", local.name-regex, ""), 0, 256), "-")
  eip-name        = local.eip-name-custom != "" ? local.eip-name-custom : trim("${local.base-name-auto}-eip", "-")
}
