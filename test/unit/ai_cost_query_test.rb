# frozen_string_literal: true

require_relative "../test_helper"

class AiCostQueryTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues

  def setup
    User.current = User.find(1) # admin: sees all AI costs
    @project = Project.find(1)
    @project.enable_module!(:ai_cost_tracking)
    @issue = @project.issues.first
  end

  def test_amount_column_is_totalable
    column = AiCostQuery.new(name: "_").available_columns.detect { |c| c.name == :amount }

    assert column.totalable
    assert_kind_of AiCostAmountColumn, column
  end

  def test_total_for_amount_sums_cents
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1000)
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 250)

    query = AiCostQuery.new(name: "_", project: @project)
    column = query.available_columns.detect { |c| c.name == :amount }

    assert_equal 1250, query.total_for(column)
  end

  def test_results_scope_filters_by_issue
    on_issue = FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 500)
    other_issue = FactoryBot.create(:issue, project: @project)
    FactoryBot.create(:ai_cost, issue: other_issue, amount_cents: 999)

    query = AiCostQuery.new(name: "_", project: @project)
    query.add_filter("issue_id", "=", [@issue.id.to_s])

    assert_equal [on_issue.id], query.results_scope.map(&:id)
  end

  def test_grouping_by_user
    query = AiCostQuery.new(name: "_", project: @project)
    query.group_by = "user"

    assert query.grouped?
    assert_equal :user, query.group_by_column.name
  end
end
