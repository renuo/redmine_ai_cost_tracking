# frozen_string_literal: true

module RedmineAiCostTracking
  module Patches
    module IssuesHelperPatch
      # Makes +format_ai_cost+ available wherever IssuesHelper is mixed in (e.g. the issue page
      # hook), since Redmine does not include every helper globally.
      include AiCostsHelper

      # Mirrors +issue_spent_hours_details+: shows the total booked AI cost as a link to the
      # project Details report (filtered to this issue's subtree), where the user can switch to the
      # Report tab, add filters, etc. When subtasks carry costs it shows "own (Total: link)".
      def issue_ai_cost_details(issue)
        return if issue.total_ai_cost_cents <= 0

        path = project_ai_costs_path(issue.project, issue_id: "~#{issue.id}", set_filter: 1)

        if issue.total_ai_cost_cents == issue.ai_cost_cents
          link_to(format_ai_cost(issue.ai_cost_cents), path)
        else
          own = issue.ai_cost_cents.positive? ? format_ai_cost(issue.ai_cost_cents) : ""
          total_link = link_to(format_ai_cost(issue.total_ai_cost_cents), path)
          "#{own} (#{l(:label_total)}: #{total_link})".html_safe
        end
      end
    end
  end
end

unless IssuesHelper.included_modules.include?(RedmineAiCostTracking::Patches::IssuesHelperPatch)
  IssuesHelper.include RedmineAiCostTracking::Patches::IssuesHelperPatch
end
