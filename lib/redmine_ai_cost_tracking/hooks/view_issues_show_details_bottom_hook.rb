# frozen_string_literal: true

module RedmineAiCostTracking
  module Hooks
    # Renders the total AI cost as an attribute row on the issue page, right next to the
    # spent-time row, linking to the drill-down list.
    class ViewIssuesShowDetailsBottomHook < Redmine::Hook::ViewListener
      render_on :view_issues_show_details_bottom,
                partial: "ai_costs/issue_detail"
    end

    # Injects the plugin stylesheet into every page.
    class ViewLayoutsBaseHtmlHeadHook < Redmine::Hook::ViewListener
      def view_layouts_base_html_head(_context = {})
        stylesheet_link_tag("ai_cost_tracking", plugin: "redmine_ai_cost_tracking")
      end
    end
  end
end
