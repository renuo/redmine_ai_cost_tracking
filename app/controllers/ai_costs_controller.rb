# frozen_string_literal: true

# Mirrors TimelogController for AI costs: a query-driven Details list and a pivot Report (both with
# filters, totals and CSV export), plus CRUD and a JSON API that AI agents use to book costs.
class AiCostsController < ApplicationController
  menu_item :ai_costs

  before_action :find_ai_cost, only: %i[show edit update destroy]
  before_action :check_editability, only: %i[edit update destroy]
  before_action :authorize, only: %i[show edit update destroy]
  before_action :find_optional_issue, only: %i[new create]
  before_action :find_optional_project, only: %i[index report]

  accept_api_auth :index, :show, :create, :update, :destroy

  rescue_from Query::StatementInvalid, with: :query_statement_invalid
  rescue_from Query::QueryError, with: :query_error

  helper :issues
  helper :timelog
  helper :queries
  include QueriesHelper
  include TimelogHelper
  include AiCostsHelper

  def index
    retrieve_query(AiCostQuery, false)
    scope = ai_cost_scope

    respond_to do |format|
      format.html do
        @entry_count = scope.count
        @entry_pages = Paginator.new @entry_count, per_page_option, params["page"]
        @ai_costs = scope.offset(@entry_pages.offset).limit(@entry_pages.per_page).to_a
        render layout: !request.xhr?
      end
      format.api do
        @entry_count = scope.count
        @offset, @limit = api_offset_and_limit
        @ai_costs = scope.offset(@offset).limit(@limit).to_a
      end
      format.csv do
        send_data(query_to_csv(scope.to_a, @query, params),
                  type: "text/csv; header=present", filename: "ai_costs.csv")
      end
    end
  end

  def report
    retrieve_query(AiCostQuery, false)
    scope = @query.results_scope

    @report = AiCostReport.new(@project, params[:criteria], params[:columns], scope)

    respond_to do |format|
      format.html { render layout: !request.xhr? }
      format.csv do
        send_data(ai_cost_report_to_csv(@report), type: "text/csv; header=present", filename: "ai_costs_report.csv")
      end
    end
  end

  def show
    respond_to do |format|
      format.html { redirect_to_referer_or(default_list_path(@ai_cost)) }
      format.api
    end
  end

  def new
    @ai_cost ||= AiCost.new(project: @project, issue: @issue, author: User.current, user: User.current)
    @ai_cost.safe_attributes = params[:ai_cost]
  end

  def create
    @ai_cost = AiCost.new(project: @project, issue: @issue, author: User.current, user: User.current)
    @ai_cost.safe_attributes = params[:ai_cost]

    if @ai_cost.project && !User.current.allowed_to?(:log_ai_costs, @ai_cost.project)
      render_403
      return
    end

    if @ai_cost.save
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_ai_cost_successful_create)
          redirect_back_or_default(default_list_path(@ai_cost))
        end
        format.api { render action: "show", status: :created, location: ai_cost_url(@ai_cost) }
      end
    else
      respond_to do |format|
        format.html { render action: "new" }
        format.api { render_validation_errors(@ai_cost) }
      end
    end
  end

  def update
    @ai_cost.safe_attributes = params[:ai_cost]
    if @ai_cost.save
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_successful_update)
          redirect_back_or_default(default_list_path(@ai_cost))
        end
        format.api { render_api_ok }
      end
    else
      respond_to do |format|
        format.html { render action: "edit" }
        format.api { render_validation_errors(@ai_cost) }
      end
    end
  end

  def destroy
    destroyed = @ai_cost.destroy && @ai_cost.destroyed?

    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_delete) if destroyed
        redirect_back_or_default(default_list_path(@ai_cost), referer: true)
      end
      format.api { destroyed ? render_api_ok : render_validation_errors(@ai_cost) }
    end
  end

  private

  def ai_cost_scope(options = {})
    @query.results_scope(options).preload(issue: %i[project tracker status], project: [], user: [], author: [])
  end

  def default_list_path(ai_cost)
    ai_cost.issue ? issue_ai_costs_path(ai_cost.issue) : project_ai_costs_path(ai_cost.project)
  end

  def find_ai_cost
    @ai_cost = AiCost.find(params[:id])
    raise Unauthorized unless @ai_cost.visible?

    @project = @ai_cost.project
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def check_editability
    render_403 unless @ai_cost.editable_by?(User.current)
  end

  def find_optional_issue
    if params[:issue_id].present?
      @issue = Issue.find(params[:issue_id])
      @project = @issue.project
      authorize
    else
      find_optional_project
    end
  rescue ActiveRecord::RecordNotFound
    render_404
  end
end
