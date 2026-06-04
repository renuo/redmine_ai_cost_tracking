# frozen_string_literal: true

FactoryBot.define do
  factory :issue do
    subject { "Test issue" }
    description { "Test issue description" }
    author { User.first }
    status { IssueStatus.first }
    project { Project.first }
    tracker { Tracker.first }
    priority { IssuePriority.first }
  end

  factory :ai_cost do
    user { User.first }
    author { User.first }
    issue { Issue.first }
    project { issue&.project || Project.first }
    amount_cents { 1250 }
    comments { "AI did work" }
    spent_on { Date.yesterday }
  end
end
