# frozen_string_literal: true

require "redmine"

require_relative "lib/redmine_ai_cost_tracking"
require_relative "lib/redmine_ai_cost_tracking/hooks/view_issues_show_details_bottom_hook"

Redmine::Plugin.register :redmine_ai_cost_tracking do
  name "Redmine AI Cost Tracking"
  author "Renuo AG"
  description "Track costs booked by AI agents on issues, mirroring Redmine time tracking."
  version RedmineAiCostTracking::VERSION
  url "https://github.com/renuo/redmine_ai_cost_tracking"
  author_url "https://github.com/renuo"

  requires_redmine version_or_higher: "6.0.0"

  settings(
    default: { "currency" => "CHF" },
    partial: "settings/ai_cost_tracking_settings"
  )

  # AI cost tracking is its own project module, enabled per project independently, with its own
  # permission section (separate from Time tracking).
  project_module :ai_cost_tracking do
    permission :view_ai_costs, { ai_costs: %i[index show report] }, read: true
    permission :log_ai_costs, { ai_costs: %i[new create] }, require: :loggedin
    permission :edit_ai_costs, { ai_costs: %i[edit update destroy] }, require: :member
    permission :edit_own_ai_costs, { ai_costs: %i[edit update destroy] }, require: :loggedin
  end

  menu :project_menu, :ai_costs,
       { controller: "ai_costs", action: "index" },
       param: :project_id, caption: :label_ai_cost_plural, after: :time_entries
end
