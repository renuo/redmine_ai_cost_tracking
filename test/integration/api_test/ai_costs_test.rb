# frozen_string_literal: true

require_relative "../../test_helper"

class AiCostsApiTest < Redmine::ApiTest::Base
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues, :enabled_modules

  def setup
    super
    Project.find(1).enable_module!(:ai_cost_tracking)
    Role.find(1).add_permission!(:view_ai_costs, :log_ai_costs)
  end

  test "POST /issues/:id/ai_costs.json books a cost in cents" do
    assert_difference "AiCost.count", 1 do
      post(
        "/issues/1/ai_costs.json",
        params: { ai_cost: { amount_cents: 1999, comments: "Code review" } },
        headers: credentials("jsmith")
      )
    end

    assert_response :created
    ai_cost = AiCost.order(id: :desc).first
    assert_equal 1999, ai_cost.amount_cents
    assert_equal Issue.find(1), ai_cost.issue
    assert_equal "jsmith", ai_cost.author.login
    assert_equal "jsmith", ai_cost.user.login
  end

  test "GET /issues/:id/ai_costs.json lists costs with totals" do
    FactoryBot.create(:ai_cost, issue: Issue.find(1), amount_cents: 500, comments: "listed")

    get "/issues/1/ai_costs.json", headers: credentials("jsmith")

    assert_response :success
    json = ActiveSupport::JSON.decode(response.body)
    assert_equal 1, json["total_count"]
    assert_equal 500, json["ai_costs"].first["amount_cents"]
    assert_not json["ai_costs"].first.key?("amount"), "API must expose only amount_cents, not amount"
  end
end
