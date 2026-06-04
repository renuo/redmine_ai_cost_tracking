# frozen_string_literal: true

require_relative "../test_helper"

class AiCostsControllerTest < Redmine::ControllerTest
  fixtures :users, :email_addresses, :roles, :projects, :members, :member_roles,
           :trackers, :issue_statuses, :enumerations, :issues, :enabled_modules

  def setup
    @project = Project.find(1)
    @project.enable_module!(:ai_cost_tracking)
    Role.find(1).add_permission!(:view_ai_costs, :log_ai_costs, :edit_ai_costs)

    @issue = @project.issues.first
    User.current = User.find(2)
    @request.session[:user_id] = 2
  end

  # --- index ---------------------------------------------------------------

  def test_index_by_issue_shows_costs_and_total
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250, comments: "Indexed cost")

    get :index, params: { issue_id: @issue.id }

    assert_response :success
    assert_select "table.list.ai-costs"
    assert_include "Indexed cost", response.body
    assert_include "CHF 12.50", response.body
  end

  def test_index_by_project_lists_all_costs
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 700, comments: "Project cost")

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_include "Project cost", response.body
  end

  def test_index_with_no_costs_shows_nodata
    get :index, params: { issue_id: @issue.id }

    assert_response :success
    assert_select "p.nodata"
  end

  def test_index_shows_totals_and_report_tab
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    get :index, params: { project_id: @project.id }

    assert_response :success
    assert_select "p.query-totals", text: /CHF 12\.50/
    assert_select "div.tabs a", text: I18n.t(:label_report)
  end

  def test_index_groups_with_currency_subtotals
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250, user: User.find(2), author: User.find(2))

    get :index, params: { project_id: @project.id, group_by: "user" }

    assert_response :success
    assert_select "tr.group span.totals", text: /CHF 12\.50/
  end

  def test_index_csv_export_renders_currency
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    get :index, params: { project_id: @project.id, format: "csv" }

    assert_response :success
    assert_includes response.media_type, "text/csv"
    assert_include "CHF 12.50", response.body
  end

  # --- report --------------------------------------------------------------

  def test_report_renders_pivot_in_currency
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    get :report, params: { project_id: @project.id, criteria: ["issue"], columns: "month" }

    assert_response :success
    assert_select "table#ai-cost-report"
    assert_include "CHF 12.50", response.body
  end

  def test_report_csv_export
    FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    get :report, params: { project_id: @project.id, criteria: ["issue"], columns: "month", format: "csv" }

    assert_response :success
    assert_includes response.media_type, "text/csv"
    assert_include "CHF 12.50", response.body
  end

  # --- new / create --------------------------------------------------------

  def test_new_renders_the_form
    get :new, params: { issue_id: @issue.id }

    assert_response :success
    assert_select "form" do
      assert_select "input[name=?]", "ai_cost[amount]"
      assert_select "select[name=?]", "ai_cost[user_id]"
    end
  end

  def test_create_books_a_cost
    assert_difference "AiCost.count", 1 do
      post :create, params: { issue_id: @issue.id, ai_cost: { amount: "5.00", comments: "Booked" } }
    end

    ai_cost = AiCost.order(:id).last
    assert_equal 500, ai_cost.amount_cents
    assert_equal @issue, ai_cost.issue
    assert_equal User.find(2), ai_cost.author
    assert_redirected_to issue_ai_costs_path(@issue)
  end

  def test_create_with_invalid_amount_rerenders_form_with_errors
    assert_no_difference "AiCost.count" do
      post :create, params: { issue_id: @issue.id, ai_cost: { amount: "0" } }
    end

    assert_response :success
    assert_select "#errorExplanation"
  end

  def test_create_denied_without_permission
    Role.find(1).remove_permission!(:log_ai_costs)

    post :create, params: { issue_id: @issue.id, ai_cost: { amount: "5.00" } }

    assert_response :forbidden
  end

  # --- show ----------------------------------------------------------------

  def test_show_redirects_to_the_issue_list
    ai_cost = FactoryBot.create(:ai_cost, issue: @issue)

    get :show, params: { id: ai_cost.id }

    assert_redirected_to issue_ai_costs_path(@issue)
  end

  # --- edit / update -------------------------------------------------------

  def test_edit_renders_the_form
    ai_cost = FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    get :edit, params: { id: ai_cost.id }

    assert_response :success
    assert_select "input[name=?][value=?]", "ai_cost[amount]", "12.5"
  end

  def test_update_changes_the_amount
    ai_cost = FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    put :update, params: { id: ai_cost.id, ai_cost: { amount: "9.99" } }

    assert_redirected_to issue_ai_costs_path(@issue)
    assert_equal 999, ai_cost.reload.amount_cents
  end

  def test_update_with_invalid_amount_rerenders_form
    ai_cost = FactoryBot.create(:ai_cost, issue: @issue, amount_cents: 1250)

    put :update, params: { id: ai_cost.id, ai_cost: { amount: "0" } }

    assert_response :success
    assert_select "#errorExplanation"
    assert_equal 1250, ai_cost.reload.amount_cents
  end

  def test_edit_denied_when_not_editable
    Role.find(1).remove_permission!(:edit_ai_costs)
    foreign_cost = FactoryBot.create(:ai_cost, issue: @issue, author: User.find(3), user: User.find(3))

    get :edit, params: { id: foreign_cost.id }

    assert_response :forbidden
  end

  # --- destroy -------------------------------------------------------------

  def test_destroy_removes_the_cost
    ai_cost = FactoryBot.create(:ai_cost, issue: @issue)

    assert_difference "AiCost.count", -1 do
      delete :destroy, params: { id: ai_cost.id }
    end

    assert_redirected_to issue_ai_costs_path(@issue)
  end
end
