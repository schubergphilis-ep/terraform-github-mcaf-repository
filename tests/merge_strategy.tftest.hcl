# Runs against the real provider: a mock provider skips the schema defaults, which are what a disabled merge
# method's commit settings must plan to.

run "setup" {
  module {
    source = "./tests/setup"
  }
}

run "squash" {
  variables {
    name                        = "merge-strategy-${run.setup.random_string}"
    merge_strategy              = "squash"
    squash_merge_commit_message = "PR_BODY"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition     = resource.github_repository.default.squash_merge_commit_title == "PR_TITLE" && resource.github_repository.default.squash_merge_commit_message == "PR_BODY"
    error_message = "Squash merge settings should follow the variables when squash merges are enabled"
  }
  assert {
    condition     = resource.github_repository.default.merge_commit_title == "MERGE_MESSAGE" && resource.github_repository.default.merge_commit_message == "PR_TITLE"
    error_message = "Merge commit settings should plan to the provider defaults when merge commits are disabled"
  }
}

run "merge" {
  variables {
    name           = "merge-strategy-${run.setup.random_string}"
    merge_strategy = "merge"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition     = resource.github_repository.default.merge_commit_title == "PR_TITLE" && resource.github_repository.default.merge_commit_message == "PR_BODY"
    error_message = "Merge commit settings should follow the variables when merge commits are enabled"
  }
  assert {
    condition     = resource.github_repository.default.squash_merge_commit_title == "COMMIT_OR_PR_TITLE" && resource.github_repository.default.squash_merge_commit_message == "COMMIT_MESSAGES"
    error_message = "Squash merge settings should plan to the provider defaults when squash merges are disabled"
  }
}

run "rebase" {
  variables {
    name           = "merge-strategy-${run.setup.random_string}"
    merge_strategy = "rebase"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition = alltrue([
      resource.github_repository.default.merge_commit_title == "MERGE_MESSAGE",
      resource.github_repository.default.merge_commit_message == "PR_TITLE",
      resource.github_repository.default.squash_merge_commit_title == "COMMIT_OR_PR_TITLE",
      resource.github_repository.default.squash_merge_commit_message == "COMMIT_MESSAGES",
    ])
    error_message = "All commit settings should plan to the provider defaults when only rebase merges are enabled"
  }
}

run "allow_variables_without_merge_strategy" {
  variables {
    name               = "merge-strategy-${run.setup.random_string}"
    allow_merge_commit = false
    allow_squash_merge = true
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition     = resource.github_repository.default.squash_merge_commit_title == "PR_TITLE" && resource.github_repository.default.squash_merge_commit_message == "COMMIT_MESSAGES"
    error_message = "Squash merge settings should follow the variables when allow_squash_merge is true"
  }
  assert {
    condition     = resource.github_repository.default.merge_commit_title == "MERGE_MESSAGE" && resource.github_repository.default.merge_commit_message == "PR_TITLE"
    error_message = "Merge commit settings should plan to the provider defaults when allow_merge_commit is false"
  }
}

run "all_methods_enabled" {
  variables {
    name = "merge-strategy-${run.setup.random_string}"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition = alltrue([
      resource.github_repository.default.merge_commit_title == "PR_TITLE",
      resource.github_repository.default.merge_commit_message == "PR_BODY",
      resource.github_repository.default.squash_merge_commit_title == "PR_TITLE",
      resource.github_repository.default.squash_merge_commit_message == "COMMIT_MESSAGES",
    ])
    error_message = "All commit settings should follow the variables when merge commits and squash merges are enabled"
  }
}
