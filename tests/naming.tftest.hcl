# Naming: <env>-<userDefinedString>-eip in the Name tag (aws_eip has no name argument; the association and the reverse DNS record
# have no name and no tags): letters, digits and hyphens, case kept, at most 256 characters (a tag value), no begin/end rule beyond
# the hyphen the cut can leave. The base is capped at 252 so that "<base>-eip" fits 256.
# The runs below cover the lengths of the Name tag (one character each, the cap, the length that fills the cap exactly and one
# below it), a cut that lands on a hyphen, an env and a name that sanitize to nothing, and a custom name at its own cap.

mock_provider "aws" {}

variables {
  env               = "Dev"
  userDefinedString = "myapp"
  tags              = { environment = "test" }
  eip               = {}
}

run "naming_convention" {
  command = plan

  assert {
    condition     = aws_eip.this.tags["Name"] == "Dev-myapp-eip"
    error_message = "Name tag must default to <env>-<userDefinedString>-eip and keep its case"
  }
  assert {
    condition     = output.name == "Dev-myapp-eip"
    error_message = "The name output must be the Name tag"
  }
}

run "naming_convention_minimum_length" {
  command = plan

  variables {
    env               = "a"
    userDefinedString = "b"
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "a-b-eip"
    error_message = "A one-character env and userDefinedString must still produce a Name tag"
  }
}

run "naming_convention_strips_disallowed_characters" {
  command = plan

  variables {
    env               = "G3Pg"
    userDefinedString = "Main app_1!"
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "G3Pg-Mainapp1-eip"
    error_message = "Characters outside letters, digits and hyphens must be stripped"
  }
}

run "naming_convention_maximum_length" {
  command = plan

  variables {
    userDefinedString = join("", [for i in range(300) : "x"])
  }

  assert {
    condition     = length(aws_eip.this.tags["Name"]) == 256 && endswith(aws_eip.this.tags["Name"], "-eip")
    error_message = "Name tag must be cut to exactly 256 characters and keep its suffix"
  }
}

run "naming_convention_truncation_boundary" {
  command = plan

  # "Dev-" is 4 characters: 248 characters of name fill the 252-character base exactly (256 with the suffix), 247 leave one free.
  variables {
    userDefinedString = join("", [for i in range(248) : "x"])
  }

  assert {
    condition     = length(aws_eip.this.tags["Name"]) == 256
    error_message = "A base that fills the cap exactly must give a 256-character name"
  }
}

run "naming_convention_one_below_the_boundary" {
  command = plan

  variables {
    userDefinedString = join("", [for i in range(247) : "x"])
  }

  assert {
    condition     = length(aws_eip.this.tags["Name"]) == 255
    error_message = "A base one below the cap must give a 255-character name"
  }
}

run "naming_convention_cut_landing_on_a_hyphen" {
  command = plan

  # The base is "Dev-" + 247 x + "-" + "yyyy": the 252-character cut ends on the hyphen at position 252, which is trimmed.
  variables {
    userDefinedString = "${join("", [for i in range(247) : "x"])}-yyyy"
  }

  assert {
    condition     = !strcontains(aws_eip.this.tags["Name"], "--") && length(aws_eip.this.tags["Name"]) == 255
    error_message = "A hyphen left at the end of the cut must be trimmed before the suffix, not doubled"
  }
}

run "naming_convention_empty_env_and_name" {
  command = plan

  variables {
    env               = "-"
    userDefinedString = "!"
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "eip"
    error_message = "A base that sanitizes to nothing must not leave a leading hyphen"
  }
}

run "naming_convention_empty_env" {
  command = plan

  variables {
    env = "!"
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "myapp-eip"
    error_message = "An env that sanitizes to nothing must not leave a leading hyphen"
  }
}

run "naming_custom_name_override" {
  command = plan

  variables {
    eip = { name = "G3Cg-Security-app 1!" }
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "G3Cg-Security-app1"
    error_message = "A custom name replaces the derived one, sanitized and with its case kept"
  }
}

run "naming_custom_name_is_capped_and_trimmed" {
  command = plan

  # 255 characters then a hyphen: the 256-character cut ends on the hyphen, which is trimmed.
  variables {
    eip = { name = "${join("", [for i in range(255) : "z"])}-y" }
  }

  assert {
    condition     = length(aws_eip.this.tags["Name"]) == 255 && !endswith(aws_eip.this.tags["Name"], "-")
    error_message = "A custom name goes through the same cut and trim as the derived one"
  }
}

run "naming_custom_name_at_the_cap" {
  command = plan

  variables {
    eip = { name = join("", [for i in range(300) : "z"]) }
  }

  assert {
    condition     = length(aws_eip.this.tags["Name"]) == 256
    error_message = "A custom name must be cut to exactly 256 characters"
  }
}

run "naming_custom_name_null_falls_back_to_the_derived_name" {
  command = plan

  variables {
    eip = { name = null }
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "Dev-myapp-eip"
    error_message = "A null name must give the derived name"
  }
}

run "naming_custom_name_that_sanitizes_to_nothing_falls_back_to_the_derived_name" {
  command = plan

  variables {
    eip = { name = "!!" }
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "Dev-myapp-eip"
    error_message = "A custom name with no allowed character must give the derived name"
  }
}

run "name_tag_follows_the_naming_standard_not_the_object_tags" {
  command = plan

  variables {
    tags = { Name = "from-wrapper", environment = "test" }
    eip  = { tags = { Name = "from-object", workload = "app" } }
  }

  assert {
    condition     = aws_eip.this.tags["Name"] == "Dev-myapp-eip" && aws_eip.this.tags["workload"] == "app" && aws_eip.this.tags["environment"] == "test"
    error_message = "The Name tag follows the naming standard; the other tags of the wrapper and the object are merged"
  }
}
