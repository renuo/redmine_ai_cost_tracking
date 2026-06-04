# frozen_string_literal: true

require_relative "../test_helper"

# Renders the real issue page through the full stack so the view hook + helper patch are exercised
# exactly as in production. This is what catches "works in the AiCosts views but blows up on the
# issue page" bugs (e.g. a helper not being available in the IssuesController context).
class IssueAiCostDisplayTest < Redmine::IntegrationTest
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues, :enabled_modules

  def setup
    super
    Project.find(1).enable_module!(:ai_cost_tracking)
    Role.find(1).add_permission!(:view_ai_costs)
    @issue = Issue.find(1)
  end

  def test_issue_page_shows_the_ai_cost_total
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    log_user("jsmith", "jsmith")
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select "div.attribute.ai-cost" do
      assert_select ".label", text: /#{Regexp.escape(I18n.t(:label_ai_cost_total))}/i
      assert_select "a", text: "12.50", href: issue_ai_costs_path(@issue)
    end
  end

  def test_issue_page_sums_subtask_costs
    child = FactoryBot.create(:issue, parent_issue_id: @issue.id)
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1000)
    FactoryBot.create(:ai_cost, issue: child, amount_cents: 250)

    log_user("jsmith", "jsmith")
    get "/issues/#{@issue.id}"

    assert_response :success
    # own amount, then the descendants total as a link
    assert_select "div.attribute.ai-cost .value", text: /10\.00.*12\.50/
  end

  def test_issue_page_hides_ai_cost_when_none_booked
    log_user("jsmith", "jsmith")
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select "div.attribute.ai-cost", count: 0
  end

  def test_issue_page_hides_ai_cost_without_permission
    Role.find(1).remove_permission!(:view_ai_costs)
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 100)

    log_user("jsmith", "jsmith")
    get "/issues/#{@issue.id}"

    assert_response :success
    assert_select "div.attribute.ai-cost", count: 0
  end
end
