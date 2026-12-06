# frozen_string_literal: true

class DashboardsController < ApplicationController
  menu_item :dashboards

  before_action :find_dashboard, except: %i[index new create]
  # Same rules as the controls on the dashboard page
  before_action :require_layout_editable, only: %i[add_block remove_block order_blocks update_layout_setting chart_summary]
  before_action :find_optional_project, only: %i[index new create]

  accept_api_auth :index, :show, :create, :update, :destroy

  helper :queries
  helper :issues
  helper :activities
  helper :watchers
  helper :additionals_routes
  helper :dashboards
  helper :additionals_issues
  helper :additionals_queries
  helper :additionals_settings

  include AdditionalsRoutesHelper
  include AdditionalsQueriesHelper
  include QueriesHelper
  include WatchersHelper
  include SortHelper

  def index
    case params[:format]
    when 'xml', 'json'
      @offset, @limit = api_offset_and_limit
    else
      @limit = per_page_option
    end

    scope = Additionals::DashboardService.new.dashboards project: @project, dashboard_type: params[:dashboard_type]
    @query_count = scope.count
    @query_pages = Paginator.new @query_count, @limit, params['page']
    @dashboards = scope.sorted
                       .limit(@limit)
                       .offset(@offset)
                       .to_a

    respond_to do |format|
      format.html { redirect_to home_path }
      format.api
    end
  end

  def show
    respond_to do |format|
      format.html { redirect_to dashboard_link_path(@dashboard.project, @dashboard) }
      format.js if request.xhr?
      format.api
    end
  end

  def new
    @dashboard = Dashboard.new project: @project,
                               author: User.current
    @dashboard.dashboard_type = assign_dashboard_type
    return render_403 unless dashboard_type_accessible?

    if params[:copy].present?
      @copy_from = Dashboard.visible.find_by id: params[:copy]
      # Security: Only allow copying from dashboards the user can edit
      # because block settings may contain sensitive data (credentials, API keys)
      @copy_from = nil unless @copy_from&.editable?
      @dashboard.copy_from @copy_from
    end
    @allowed_projects = @dashboard.allowed_target_projects
  end

  def edit
    return render_403 unless @dashboard.editable?

    @allowed_projects = @dashboard.allowed_target_projects

    respond_to do |format|
      format.html
      format.api
    end
  end

  def create
    @dashboard = Dashboard.new author: User.current
    @dashboard.safe_attributes = params[:dashboard]
    @dashboard.dashboard_type = assign_dashboard_type
    return render_403 unless dashboard_type_accessible?

    @dashboard.role_ids = params[:dashboard][:role_ids] if params[:dashboard].present?

    # Copy layout and settings from source dashboard if copying
    # Security: Only allow copying from dashboards the user can edit
    # because block settings may contain sensitive data (credentials, API keys)
    if params[:copy].present?
      copy_from = Dashboard.visible.find_by id: params[:copy]
      if copy_from&.editable?
        @dashboard.layout = copy_from.layout.deep_dup
        @dashboard.layout_settings = copy_from.layout_settings.deep_dup
      end
    end

    @allowed_projects = @dashboard.allowed_target_projects

    if @dashboard.save
      respond_to do |format|
        format.html do
          flash[:notice] = flash_msg :create
          redirect_to dashboard_link_path(@project, @dashboard)
        end
        format.api { render action: :show, status: :created, location: dashboard_url(@dashboard, project_id: @project) }
      end
    else
      respond_to do |format|
        format.html { render :new }
        format.api  { render_validation_errors @dashboard }
      end
    end
  end

  def update
    return render_403 unless @dashboard.editable?

    # should be set before dashboard object has modified
    @allowed_projects = @dashboard.allowed_target_projects

    @dashboard.safe_attributes = params[:dashboard]
    @dashboard.role_ids = params[:dashboard][:role_ids] if params[:dashboard].present?

    @project = @dashboard.project if @project && @dashboard.project_id.present? && @dashboard.project != @project

    if @dashboard.save
      flash[:notice] = flash_msg :update
      respond_to do |format|
        format.html { redirect_to dashboard_link_path(@project, @dashboard) }
        format.api  { render_api_ok }
      end
    else
      respond_to do |format|
        format.html { render :edit }
        format.api  { render_validation_errors @dashboard }
      end
    end
  end

  def destroy
    return render_403 unless @dashboard.deletable?

    begin
      @dashboard.destroy!
      flash[:notice] = flash_msg :delete
      respond_to do |format|
        format.html { redirect_to dashboard_page_path(@project, @dashboard.dashboard_type) }
        format.api  { render_api_ok }
      end
    rescue ActiveRecord::RecordNotDestroyed
      flash[:error] = flash_msg :delete_error, obj: @dashboard
      redirect_to dashboard_path(@dashboard)
    end
  end

  def lock
    return render_403 unless @dashboard.editable?

    @dashboard.update! locked: true
    flash[:notice] = l :notice_successful_update
    redirect_to dashboard_link_path(@project, @dashboard)
  end

  def unlock
    return render_403 unless @dashboard.editable?

    @dashboard.update! locked: false
    flash[:notice] = l :notice_successful_update
    redirect_to dashboard_link_path(@project, @dashboard)
  end

  # Invalid settings are not saved, the open settings form shows the errors
  def update_layout_setting
    block_settings = params[:settings] || {}
    # Like add_block: only blocks the user can use here
    return render_404 unless block_settings.keys.all? { |block| @dashboard.content.find_block block }
    # Settings of a block are an object, as the blocks API requires
    return head :unprocessable_content unless block_settings.values.all? { |settings| settings.respond_to? :to_unsafe_hash }

    @block_errors = {}
    block_settings.each do |block, settings|
      errors = @dashboard.update_block_settings block, settings.to_unsafe_hash
      @block_errors[block] = errors if errors.any?
    end

    if @block_errors.any?
      render status: :unprocessable_content
    else
      @dashboard.save!
      @updated_blocks = block_settings.keys
    end
  end

  # What a chart block shows with the values of its open settings form, which
  # are not stored yet: the summary with its values set off and the title it
  # has without one
  # params[:block] : id of the block, params[:settings][block] : its settings
  def chart_summary
    block = params[:block].to_s
    return render_404 unless @dashboard.content.find_block(block).is_a? DashboardBlocks::QueryChartBlock

    settings = @dashboard.permitted_block_settings block, params.dig(:settings, block)&.to_unsafe_h
    chart = @dashboard.content.dashboard_block(block, settings:, dashboard: @dashboard).chart
    render json: { summary_html: helpers.query_chart_summary(chart), title: chart.title }
  end

  # The block is added on top of the page
  # params[:block] : id of the block to add
  def add_block
    @block = params[:block]
    if @dashboard.add_block @block
      @dashboard.save!
      respond_to do |format|
        format.html do
          request.xhr? ? render : redirect_to(dashboard_link_path(@project, @dashboard))
        end
      end
    else
      render_error status: 422
    end
  end

  # params[:block] : id of the block to remove
  def remove_block
    @block = params[:block]
    @dashboard.remove_block @block
    @dashboard.save!
    respond_to do |format|
      format.html do
        request.xhr? ? render : redirect_to(dashboard_link_path(@project, @dashboard))
      end
    end
  end

  # Change blocks order
  # params[:group] : group to order (top, left or right)
  # params[:blocks] : array of block ids of the group
  def order_blocks
    @dashboard.order_blocks params[:group], params[:blocks]
    @dashboard.save!
    head :ok
  end

  private

  def require_layout_editable
    render_403 unless @dashboard.layout_editable?
  end

  # A type with a page of its own may be restricted to some users (e.g. admins).
  # An unknown type is left to the validation of the dashboard.
  def dashboard_type_accessible?
    content_class = Dashboard.content_class_of @dashboard.dashboard_type
    content_class.nil? || content_class.blocks_accessible?(User.current)
  end

  def assign_dashboard_type
    if params['dashboard_type'].present?
      params['dashboard_type']
    elsif params['dashboard'].present? && params['dashboard']['dashboard_type'].present?
      params['dashboard']['dashboard_type']
    elsif @project.nil?
      DashboardContentWelcome::TYPE_NAME
    else
      DashboardContentProject::TYPE_NAME
    end
  end

  def find_dashboard
    @dashboard = Dashboard.find params[:id]
    raise ::Unauthorized unless @dashboard.visible?

    if @dashboard.dashboard_type == DashboardContentProject::TYPE_NAME && @dashboard.project.nil?
      # find_project* set @project as a side effect; their return value is not
      # guaranteed to be the project, so read @project afterwards.
      if params[:dashboard].present? && params[:dashboard][:content_project_id].present?
        find_project params[:dashboard][:content_project_id]
      else
        find_project_by_project_id
      end
    else
      @project = @dashboard.project
    end
    # A dashboard for all projects shows the project of the request, which
    # find_project does not check
    return deny_access if @project && !User.current.allowed_to?(:view_project, @project)

    # blocks read the project from content_project, also on a project bound dashboard
    @dashboard.content_project = @project
  rescue ActiveRecord::RecordNotFound
    render_404
  end
end
