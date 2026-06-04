# frozen_string_literal: true

require_relative "../test_helper"

class AiCostTest < ActiveSupport::TestCase
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues

  def setup
    User.current = User.find(1)
  end

  def test_factory_is_valid
    assert FactoryBot.build(:ai_cost).valid?
  end

  def test_amount_cents_must_be_a_positive_integer
    assert_not FactoryBot.build(:ai_cost, amount_cents: 0).valid?
    assert_not FactoryBot.build(:ai_cost, amount_cents: -5).valid?
  end

  def test_amount_setter_converts_decimal_to_cents
    ai_cost = AiCost.new
    ai_cost.amount = "12.50"
    assert_equal 1250, ai_cost.amount_cents
    assert_in_delta 12.50, ai_cost.amount, 0.001
  end

  def test_amount_setter_accepts_comma_decimal_separator
    ai_cost = AiCost.new
    ai_cost.amount = "9,99"
    assert_equal 999, ai_cost.amount_cents
  end

  def test_project_is_derived_from_issue
    issue = Issue.first
    ai_cost = AiCost.new(issue: issue, user: User.first, author: User.first,
                         amount_cents: 100, spent_on: Date.yesterday)
    assert ai_cost.valid?
    assert_equal issue.project, ai_cost.project
  end

  def test_spent_on_populates_period_columns_for_the_report
    ai_cost = FactoryBot.build(:ai_cost, spent_on: Date.new(2026, 1, 15))

    assert_equal 2026, ai_cost.tyear
    assert_equal 1, ai_cost.tmonth
    assert_equal Date.new(2026, 1, 15).cweek, ai_cost.tweek
  end

  def test_issue_totals_include_descendants
    parent = FactoryBot.create(:issue)
    child = FactoryBot.create(:issue, parent_issue_id: parent.id)
    FactoryBot.create(:ai_cost, issue: parent, amount_cents: 1000)
    FactoryBot.create(:ai_cost, issue: child, amount_cents: 250)

    parent.reload
    assert_equal 1000, parent.ai_cost_cents
    assert_equal 1250, parent.total_ai_cost_cents
  end
end
