# frozen_string_literal: true

require_relative "../test_helper"

class AiCostReportTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues

  def setup
    User.current = User.find(1)
    @project = Project.find(1)
    @project.enable_module!(:ai_cost_tracking)
    @issue = @project.issues.first
  end

  def report_for(criteria, columns = "month")
    scope = AiCostQuery.new(name: "_", project: @project).results_scope
    AiCostReport.new(@project, criteria, columns, scope)
  end

  def test_pivots_amounts_by_issue_and_month
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1000, spent_on: Date.new(2026, 1, 15))
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 250, spent_on: Date.new(2026, 1, 20))

    report = report_for(["issue"], "month")

    assert_equal 1250, report.total_amount
    assert_includes report.periods, "2026-1"
    assert_equal 1, report.amounts.map { |r| r["issue"] }.uniq.size
  end

  def test_empty_criteria_produces_no_amounts
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1000)

    report = report_for([])

    assert_nil report.amounts
  end

  def test_ignores_unknown_criteria
    report = report_for(%w[bogus user])

    assert_equal ["user"], report.criteria
  end

  def test_caps_criteria_at_three
    report = report_for(%w[project status version category])

    assert_equal 3, report.criteria.size
  end
end
