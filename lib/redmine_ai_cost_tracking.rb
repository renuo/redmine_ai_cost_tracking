# frozen_string_literal: true

module RedmineAiCostTracking
  VERSION = "0.1.0"

  def self.root
    File.dirname(__FILE__, 2)
  end
end

require_relative "redmine_ai_cost_tracking/patches/issue_patch"
require_relative "redmine_ai_cost_tracking/patches/project_patch"
require_relative "redmine_ai_cost_tracking/patches/issues_helper_patch"
require_relative "redmine_ai_cost_tracking/patches/queries_helper_patch"
