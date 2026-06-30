# frozen_string_literal: true

module RedmineAiCostTracking
  module Patches
    # Renders the AI cost amount column as a formatted amount everywhere the generic query grid touches it
    # (cells, overall totals, per-group subtotals, CSV) — analogous to how core special-cases :hours.
    #
    # Uses alias_method_chain (rather than prepend) so it composes cleanly with other plugins that
    # already chain these same QueriesHelper methods (e.g. redmine_contacts).
    module QueriesHelperPatch
      def self.included(base)
        base.send(:include, InstanceMethods)
        base.class_eval do
          alias_method :column_value_without_ai_cost, :column_value
          alias_method :column_value, :column_value_with_ai_cost
          alias_method :total_tag_without_ai_cost, :total_tag
          alias_method :total_tag, :total_tag_with_ai_cost
          alias_method :csv_value_without_ai_cost, :csv_value
          alias_method :csv_value, :csv_value_with_ai_cost
        end
      end

      module InstanceMethods
        include AiCostsHelper

        def column_value_with_ai_cost(column, item, value)
          return format_ai_cost(value) if column.is_a?(AiCostAmountColumn)

          column_value_without_ai_cost(column, item, value)
        end

        def total_tag_with_ai_cost(column, value)
          return total_tag_without_ai_cost(column, value) unless column.is_a?(AiCostAmountColumn)

          label = content_tag("span", "#{column.caption}:")
          formatted = content_tag("span", format_ai_cost(value), class: "value")
          content_tag("span", label + " " + formatted, class: "total-for-#{column.name.to_s.dasherize}")
        end

        def csv_value_with_ai_cost(column, object, value)
          return format_ai_cost(value) if column.is_a?(AiCostAmountColumn)

          csv_value_without_ai_cost(column, object, value)
        end
      end
    end
  end
end

unless QueriesHelper.included_modules.include?(RedmineAiCostTracking::Patches::QueriesHelperPatch)
  QueriesHelper.send(:include, RedmineAiCostTracking::Patches::QueriesHelperPatch)
end
