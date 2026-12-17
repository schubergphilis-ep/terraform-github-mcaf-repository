variable "access" {
  type        = map(string)
  default     = {}
  description = "An optional map with GitHub team slugs (or numeric team IDs) and their access level to the repository. The access level is a built-in role (`admin`, `maintain`, `pull`, `push` or `triage`) or the name of a custom repository role"

  validation {
    condition     = alltrue([for k in keys(var.access) : can(regex("^[a-z0-9_-]+$", k))])
    error_message = "Keys of var.access must be GitHub team slugs or numeric IDs (lowercase letters, digits, hyphens or underscores), not team display names."
  }

  validation {
    condition     = alltrue([for value in values(var.access) : value != "" && value == trimspace(value)])
    error_message = "The values in the map cannot be empty"
  }
}

variable "actions_access_level" {
  type        = string
  default     = null
  description = "Control how this repository is used by GitHub Actions workflows in other repositories"

  validation {
    condition     = var.actions_access_level == null || can(regex("^(none|user|organization|enterprise)$", var.actions_access_level))
    error_message = "The value of the variable 'actions_access_level' must be one of 'none', 'user', 'organization' or 'enterprise'"
  }
}

variable "actions_secrets" {
  type        = map(string)
  default     = {}
  description = "An optional map with GitHub action secrets"
}

variable "actions_variables" {
  type        = map(string)
  default     = {}
  description = "An optional map with GitHub Actions variables"
}

variable "allow_auto_merge" {
  type        = bool
  default     = true
  description = "Enable allow auto-merging pull requests on the repository"
}

variable "allow_merge_commit" {
  type        = bool
  default     = true
  description = "Enable merge commits on the repository"
}

variable "allow_rebase_merge" {
  type        = bool
  default     = true
  description = "Enable rebase merges on the repository"
}

variable "allow_squash_merge" {
  type        = bool
  default     = true
  description = "Enable squash merges on the repository"
}

variable "allow_update_branch" {
  type        = bool
  default     = true
  description = "Enable to allow suggestions to update pull request branches"
}

variable "app_installation_ids" {
  type        = set(string)
  default     = []
  description = "Set of GitHub App installation IDs to associate with the repository"
}

variable "archive_on_destroy" {
  type        = bool
  default     = false
  description = "Set to true to archive the repository instead of deleting on destroy"
}

variable "archived" {
  type        = bool
  default     = false
  description = "Specifies if the repository should be archived"
}

variable "auto_init" {
  type        = bool
  default     = true
  description = "Disable to not produce an initial commit in the repository"
}

variable "autolink_references" {
  type = map(object({
    is_alphanumeric = optional(bool, false)
    url_template    = string
  }))
  default     = {}
  description = "Optional map with autolink reference key prefix and their corresponding URL templates"
  nullable    = false
}

variable "branch_protection_type" {
  type        = string
  default     = "classic"
  description = "Whether branches are protected with classic branch protection (`classic`, configured via `default_branch_protection` and `branches`) or repository rulesets (`ruleset`, configured via `branch_rulesets`). In both modes `use_branch_protection` selects the protected branches"

  validation {
    condition     = contains(["classic", "ruleset"], var.branch_protection_type)
    error_message = "The value of 'branch_protection_type' must be one of 'classic' or 'ruleset'."
  }
}

variable "branch_rulesets" {
  type = map(object({
    enforcement = optional(string, "active")

    bypass_actors = optional(
      list(object({
        actor_id    = optional(number)
        actor_type  = string
        bypass_mode = optional(string, "always")
      })),
      [
        { actor_id = 5, actor_type = "RepositoryRole", bypass_mode = "always" }, # Repository admins
        { actor_id = null, actor_type = "OrganizationAdmin", bypass_mode = "always" },
      ]
    )

    conditions = optional(object({
      ref_name = object({
        exclude = optional(list(string), [])
        include = list(string)
      })
    }))

    rules = optional(object({
      creation                         = optional(bool, false)
      deletion                         = optional(bool, true)
      non_fast_forward                 = optional(bool, true)
      required_deployment_environments = optional(list(string), [])
      required_linear_history          = optional(bool, false)
      required_signatures              = optional(bool, true)
      update                           = optional(bool, false)

      merge_queue = optional(object({
        check_response_timeout_minutes    = optional(number, 60)
        grouping_strategy                 = optional(string, "ALLGREEN")
        max_entries_to_build              = optional(number, 5)
        max_entries_to_merge              = optional(number, 5)
        min_entries_to_merge              = optional(number, 1)
        min_entries_to_merge_wait_minutes = optional(number, 5)
      }))

      pull_request = optional(object({
        allowed_merge_methods             = optional(list(string))
        dismiss_stale_reviews_on_push     = optional(bool, true)
        require_code_owner_review         = optional(bool, true)
        require_last_push_approval        = optional(bool, false)
        required_approving_review_count   = optional(number, 1)
        required_review_thread_resolution = optional(bool, false)
      }))

      required_status_checks = optional(object({
        do_not_enforce_on_create             = optional(bool, false)
        strict_required_status_checks_policy = optional(bool, false)

        required_checks = set(object({
          context        = string
          integration_id = optional(number)
        }))
      }))
    }), {})
  }))
  default = {
    "Branch protection" = {
      rules = { pull_request = {} }
    }
  }
  description = "Branch rulesets to create when `branch_protection_type` is `ruleset`, keyed by ruleset name. A ruleset without `conditions` protects every managed branch that has `use_branch_protection` set. Repository and organization admins can bypass a ruleset unless `bypass_actors` is set to `[]`. Pull requests are only required when `rules.pull_request` is set, and a merge queue is only required when `rules.merge_queue` is set, which also requires `rules.pull_request`"
  nullable    = false

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      try(length(v.rules.required_status_checks.required_checks) > 0, true)
    ])
    error_message = "'required_checks' must contain at least one check when 'required_status_checks' is set."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      v.rules.merge_queue == null || v.rules.pull_request != null
    ])
    error_message = "'pull_request' must be set when 'merge_queue' is set, because a merge queue only merges pull requests."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      try(contains(["ALLGREEN", "HEADGREEN"], v.rules.merge_queue.grouping_strategy), true)
    ])
    error_message = "'merge_queue.grouping_strategy' must be one of 'ALLGREEN' or 'HEADGREEN'."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      try(v.rules.merge_queue.min_entries_to_merge <= v.rules.merge_queue.max_entries_to_merge, true)
    ])
    error_message = "'merge_queue.min_entries_to_merge' must not be greater than 'merge_queue.max_entries_to_merge'."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      try(alltrue([
        for n in [v.rules.merge_queue.max_entries_to_build, v.rules.merge_queue.max_entries_to_merge, v.rules.merge_queue.min_entries_to_merge] :
        n >= 0 && n <= 100 && floor(n) == n
      ]), true)
    ])
    error_message = "'merge_queue.max_entries_to_build', 'merge_queue.max_entries_to_merge' and 'merge_queue.min_entries_to_merge' must be whole numbers between 0 and 100."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      try(
        v.rules.merge_queue.check_response_timeout_minutes >= 1 && v.rules.merge_queue.check_response_timeout_minutes <= 360 && floor(v.rules.merge_queue.check_response_timeout_minutes) == v.rules.merge_queue.check_response_timeout_minutes &&
        v.rules.merge_queue.min_entries_to_merge_wait_minutes >= 0 && v.rules.merge_queue.min_entries_to_merge_wait_minutes <= 360 && floor(v.rules.merge_queue.min_entries_to_merge_wait_minutes) == v.rules.merge_queue.min_entries_to_merge_wait_minutes,
        true
      )
    ])
    error_message = "'merge_queue.check_response_timeout_minutes' must be a whole number between 1 and 360, and 'merge_queue.min_entries_to_merge_wait_minutes' between 0 and 360."
  }

  validation {
    condition = alltrue([
      for _, v in var.branch_rulesets :
      v.rules.merge_queue == null ? true :
      try(v.rules.pull_request.allowed_merge_methods, null) == null ? true :
      contains(v.rules.pull_request.allowed_merge_methods, lower(local.merge_queue_merge_method))
    ])
    error_message = "The merge queue uses the repository's merge method '${lower(local.merge_queue_merge_method)}', which must be in 'pull_request.allowed_merge_methods' of every ruleset that sets 'merge_queue'."
  }
}

variable "branches" {
  type = map(object({
    source_branch         = optional(string)
    source_sha            = optional(string)
    use_branch_protection = optional(bool, true)

    branch_protection = optional(object({
      allows_force_pushes    = optional(bool, false)
      enforce_admins         = optional(bool, false)
      force_push_bypassers   = optional(list(string), [])
      require_signed_commits = optional(bool, true)

      required_checks = optional(object({
        strict   = optional(bool)
        contexts = optional(list(string))
      }))

      restrict_pushes = optional(object({
        blocks_creations = optional(bool)
        push_allowances  = optional(list(string))
      }))

      required_reviews = optional(object({
        dismiss_stale_reviews           = optional(bool, true)
        dismissal_restrictions          = optional(list(string))
        pull_request_bypassers          = optional(list(string))
        require_code_owner_reviews      = optional(bool, true)
        require_last_push_approval      = optional(bool, null)
        required_approving_review_count = optional(number, 1)
      }))
    }), null)
  }))
  default     = {}
  description = "An optional map with GitHub branches to create"

  validation {
    condition = alltrue([
      for _, v in var.branches :
      try(!v.branch_protection.allows_force_pushes || length(v.branch_protection.force_push_bypassers) == 0, true)
    ])
    error_message = "'allows_force_pushes' must be false when 'force_push_bypassers' is set, because the bypassers list already grants force push access."
  }

  validation {
    condition     = var.branch_protection_type == "classic" || alltrue([for _, v in var.branches : v.branch_protection == null])
    error_message = "'branch_protection' is only used when 'branch_protection_type' is 'classic'. Configure rulesets with 'branch_rulesets' instead."
  }
}

variable "custom_properties" {
  type = map(object({
    property_name  = string
    property_type  = string
    property_value = list(string)
  }))
  default     = {}
  description = "An optional map of custom properties to set on the repository. The custom properties need to be defined on the org level beforehand to be used here."

  validation {
    condition     = alltrue([for v in values(var.custom_properties) : can(regex("^(single_select|multi_select|string|true_false)$", v.property_type))])
    error_message = "The value of 'property_type' must be one of 'single_select', 'multi_select', 'string' or 'true_false'"
  }
}

variable "default_branch" {
  type        = string
  default     = "main"
  description = "Name of the default branch for the GitHub repository"
}

variable "default_branch_protection" {
  type = object({
    allows_force_pushes    = optional(bool, false)
    enforce_admins         = optional(bool, false)
    force_push_bypassers   = optional(list(string), [])
    require_signed_commits = optional(bool, true)

    required_checks = optional(object({
      strict   = optional(bool)
      contexts = optional(list(string))
    }))

    required_reviews = optional(object({
      dismiss_stale_reviews           = optional(bool, true)
      dismissal_restrictions          = optional(list(string))
      pull_request_bypassers          = optional(list(string))
      require_code_owner_reviews      = optional(bool, true)
      require_last_push_approval      = optional(bool, null)
      required_approving_review_count = optional(number, 1)
    }))

    restrict_pushes = optional(object({
      blocks_creations = optional(bool)
      push_allowances  = optional(list(string))
    }))
  })
  default = {
    enforce_admins         = false
    require_signed_commits = true

    required_reviews = {
      dismiss_stale_reviews           = true
      required_approving_review_count = 1
      require_code_owner_reviews      = true
    }
  }
  description = "Default branch protection settings for managed branches"

  validation {
    condition     = !var.default_branch_protection.allows_force_pushes || length(var.default_branch_protection.force_push_bypassers) == 0
    error_message = "'allows_force_pushes' must be false when 'force_push_bypassers' is set, because the bypassers list already grants force push access."
  }
}

variable "delete_branch_on_merge" {
  type        = bool
  default     = true
  description = "Automatically delete head branch after a pull request is merged"
}

variable "dependabot_enabled" {
  type        = bool
  default     = false
  description = "Set to true to enable Dependabot alerts and security updates"

  validation {
    condition     = (!var.dependabot_enabled) || var.vulnerability_alerts
    error_message = "Vulnerability alerts must be enabled to use Dependabot"
  }
}

variable "dependabot_plaintext_secrets" {
  type        = map(string)
  default     = {}
  description = "Map with plaintext Dependabot secrets"
}

variable "dependabot_encrypted_secrets" {
  type        = map(string)
  default     = {}
  description = "Map with encrypted Dependabot secrets"
}

variable "description" {
  type        = string
  default     = null
  description = "A description for the GitHub repository"
}

variable "environments" {
  type = map(object({
    secrets    = optional(map(string), {})
    variables  = optional(map(string), {})
    wait_timer = optional(number, null)

    deployment_policy = optional(object({
      branch_patterns = optional(set(string), [])
      tag_patterns    = optional(set(string), [])
    }))

    reviewers = optional(object({
      teams = optional(list(string)) # Use team names here
      users = optional(list(string)) # Use user names here
    }))
  }))
  default     = {}
  description = "An optional map of GitHub environments to configure"
}

variable "gitignore_template" {
  type        = string
  default     = null
  description = "The name of the template without the extension"
}

variable "has_discussions" {
  type        = bool
  default     = false
  description = "To enable GitHub Discussions features on the repository"
}

variable "has_issues" {
  type        = bool
  default     = false
  description = "To enable GitHub Issues features on the repository"
}

variable "has_projects" {
  type        = bool
  default     = false
  description = "To enable GitHub Projects features on the repository"
}

variable "has_wiki" {
  type        = bool
  default     = false
  description = "To enable GitHub Wiki features on the repository"
}

variable "is_template" {
  type        = bool
  default     = false
  description = "To mark this repository as a template repository"
}

variable "homepage_url" {
  type        = string
  default     = null
  description = "URL of a page describing the project"
}

variable "license_template" {
  type        = string
  default     = null
  description = "The name of the (case sensitive) license template to use"
}

variable "merge_commit_message" {
  type        = string
  default     = "PR_BODY"
  description = "The default commit message for merge commits. Only applied when merge commits are enabled"

  validation {
    condition     = can(regex("^(PR_BODY|PR_TITLE|BLANK)$", var.merge_commit_message))
    error_message = "The value of the variable 'merge_commit_message' must be one of 'PR_BODY', 'PR_TITLE' or 'BLANK'"
  }
}

variable "merge_commit_title" {
  type        = string
  default     = "PR_TITLE"
  description = "The default commit title for merge commits. Only applied when merge commits are enabled"

  validation {
    condition     = can(regex("^(PR_TITLE|MERGE_MESSAGE)$", var.merge_commit_title))
    error_message = "The value of the variable 'merge_commit_title' must be one of 'PR_TITLE' or 'MERGE_MESSAGE'"
  }
}

variable "merge_strategy" {
  type        = string
  default     = null
  description = "The merge strategy to use for pull requests"

  validation {
    condition     = var.merge_strategy == null || can(regex("^(merge|rebase|squash)$", lower(var.merge_strategy)))
    error_message = "The value of the variable 'merge_strategy' must be one of 'merge', 'rebase' or 'squash'"
  }
}

variable "name" {
  type        = string
  description = "The name of the repository"
}

variable "pages" {
  type = object({
    build_type     = string
    branch         = optional(string)
    cname          = optional(string)
    https_enforced = optional(bool)
    path           = optional(string, "/")
    public         = optional(bool)
  })

  default     = null
  description = "The repository's GitHub Pages configuration."

  validation {
    condition     = (var.pages == null || try(contains(["legacy", "workflow"], var.pages.build_type), false))
    error_message = "The value of the variable 'build_type' must be either 'legacy' or 'workflow'"
  }

  validation {
    condition     = (var.pages == null || try(var.pages.build_type != "legacy" || (var.pages.branch != null && var.pages.branch != ""), true))
    error_message = "The variable 'branch' is required when 'build_type' is set to 'legacy'"
  }

  validation {
    condition     = (var.pages == null || try(var.pages.https_enforced != true || (var.pages.cname != null && var.pages.cname != ""), true))
    error_message = "The variable 'cname' is required when 'https_enforced' is set to true"
  }
}

variable "repository_files" {
  type = map(object({
    branch              = optional(string)
    commit_message      = optional(string)
    commit_prefix       = optional(string)
    content             = string
    managed             = optional(bool, true)
    overwrite_on_create = optional(bool, false)
    skip_ci             = optional(bool, false)
  }))
  default     = {}
  description = "A map of GitHub repository files that should be created"

  validation {
    condition = alltrue([
      for k, v in var.repository_files :
      v.commit_message == null || (v.commit_prefix == null && !v.skip_ci)
    ])
    error_message = "The 'commit_message' attribute is mutually exclusive with 'commit_prefix' and 'skip_ci'."
  }
}

variable "secret_protection" {
  type = object({
    enabled         = bool
    push_protection = optional(bool, true)
  })
  default     = null
  description = "Configures the GitHub Secret Protection add-on (secret scanning and push protection). On private and internal repositories this requires a Secret Protection license, billed per active committer. Leave `null` to not manage these settings."
}

variable "source_repo" {
  type        = string
  default     = null
  description = "The source repository to create this repository from in format owner/repo"

  validation {
    condition     = var.source_repo == null || can(regex("^[^/]+/[^/]+$", var.source_repo))
    error_message = "The value of the variable 'source_repo' must be in format 'owner/repo'"
  }
}

variable "squash_merge_commit_message" {
  type        = string
  default     = "COMMIT_MESSAGES"
  description = "The default commit message for squash merges. Only applied when squash merges are enabled"

  validation {
    condition     = can(regex("^(PR_BODY|COMMIT_MESSAGES|BLANK)$", var.squash_merge_commit_message))
    error_message = "The value of the variable 'squash_merge_commit_message' must be one of 'PR_BODY', 'COMMIT_MESSAGES' or 'BLANK'"
  }
}

variable "squash_merge_commit_title" {
  type        = string
  default     = "PR_TITLE"
  description = "The default commit title for squash merges. Only applied when squash merges are enabled"

  validation {
    condition     = can(regex("^(PR_TITLE|COMMIT_OR_PR_TITLE)$", var.squash_merge_commit_title))
    error_message = "The value of the variable 'squash_merge_commit_title' must be one of 'PR_TITLE' or 'COMMIT_OR_PR_TITLE'"
  }
}

variable "tag_protection" {
  type        = string
  default     = null
  description = "The repository tag protection pattern"
}

variable "template_repository" {
  type = object({
    owner      = string
    repository = string
  })
  default     = null
  description = "The settings of the template repostitory to use on creation"
}

variable "topics" {
  type        = list(string)
  default     = []
  description = "A list of topics to set on the repository"
}

variable "visibility" {
  type        = string
  default     = "private"
  description = "Set the GitHub repository as public, private or internal"
}

variable "vulnerability_alerts" {
  type        = bool
  default     = true
  description = "Set to true to enable security alerts for vulnerable dependencies"
}

variable "workflow_permissions" {
  type = object({
    default_workflow_permissions     = optional(string, null)
    can_approve_pull_request_reviews = optional(bool, false)
  })
  default     = null
  description = "An optional object to configure GitHub Actions workflow permissions for the repository"

  validation {
    condition     = var.workflow_permissions == null || try(var.workflow_permissions.default_workflow_permissions, null) == null || can(regex("^(read|write)$", var.workflow_permissions.default_workflow_permissions))
    error_message = "The value of 'default_workflow_permissions' must be one of 'read' or 'write'"
  }
}
