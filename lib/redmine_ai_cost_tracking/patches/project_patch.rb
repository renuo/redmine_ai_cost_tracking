# frozen_string_literal: true

module RedmineAiCostTracking
  module Patches
    module ProjectPatch
    end
  end
end

unless Project.included_modules.include?(RedmineAiCostTracking::Patches::ProjectPatch)
  Project.has_many :ai_costs, dependent: :destroy
  Project.include RedmineAiCostTracking::Patches::ProjectPatch
end
