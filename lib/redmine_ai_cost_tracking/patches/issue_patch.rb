# frozen_string_literal: true

module RedmineAiCostTracking
  module Patches
    module IssuePatch
      # Total amount in cents booked directly on this issue.
      def ai_cost_cents
        @ai_cost_cents ||= ai_costs.sum(:amount_cents) || 0
      end

      # Total amount in cents booked on this issue and its descendants.
      def total_ai_cost_cents
        @total_ai_cost_cents ||=
          if leaf?
            ai_cost_cents
          else
            self_and_descendants.joins(:ai_costs).sum("#{AiCost.table_name}.amount_cents").to_i
          end
      end
    end
  end
end

unless Issue.included_modules.include?(RedmineAiCostTracking::Patches::IssuePatch)
  Issue.has_many :ai_costs, dependent: :destroy
  Issue.include RedmineAiCostTracking::Patches::IssuePatch
end
