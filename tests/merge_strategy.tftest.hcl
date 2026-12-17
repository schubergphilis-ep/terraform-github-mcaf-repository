mock_provider "github" {}

run "setup" {
  module {
    source = "./tests/setup"
  }
}

run "squash_leaves_merge_commit_settings_unset" {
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
    condition     = resource.github_repository.default.squash_merge_commit_message == "PR_BODY"
    error_message = "squash_merge_commit_message should be set when squash merges are enabled"
  }
  assert {
    condition     = resource.github_repository.default.squash_merge_commit_title == "PR_TITLE"
    error_message = "squash_merge_commit_title should be set when squash merges are enabled"
  }
  assert {
    condition     = resource.github_repository.default.merge_commit_message == null && resource.github_repository.default.merge_commit_title == null
    error_message = "Merge commit settings should be left unset when merge commits are disabled"
  }
}

run "merge_leaves_squash_settings_unset" {
  variables {
    name           = "merge-strategy-${run.setup.random_string}"
    merge_strategy = "merge"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition     = resource.github_repository.default.merge_commit_message == "PR_BODY" && resource.github_repository.default.merge_commit_title == "PR_TITLE"
    error_message = "Merge commit settings should be set when merge commits are enabled"
  }
  assert {
    condition     = resource.github_repository.default.squash_merge_commit_message == null && resource.github_repository.default.squash_merge_commit_title == null
    error_message = "Squash merge settings should be left unset when squash merges are disabled"
  }
}

run "rebase_leaves_all_settings_unset" {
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
      resource.github_repository.default.merge_commit_message == null,
      resource.github_repository.default.merge_commit_title == null,
      resource.github_repository.default.squash_merge_commit_message == null,
      resource.github_repository.default.squash_merge_commit_title == null,
    ])
    error_message = "Commit settings should be left unset when only rebase merges are enabled"
  }
}

run "all_methods_enabled_sets_all_settings" {
  variables {
    name = "merge-strategy-${run.setup.random_string}"
  }

  module {
    source = "./"
  }

  command = plan

  assert {
    condition = alltrue([
      resource.github_repository.default.merge_commit_message == "PR_BODY",
      resource.github_repository.default.merge_commit_title == "PR_TITLE",
      resource.github_repository.default.squash_merge_commit_message == "COMMIT_MESSAGES",
      resource.github_repository.default.squash_merge_commit_title == "PR_TITLE",
    ])
    error_message = "All commit settings should be set when merge commits and squash merges are enabled"
  }
}
