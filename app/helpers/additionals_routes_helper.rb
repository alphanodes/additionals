# frozen_string_literal: true

module AdditionalsRoutesHelper
  # Gantt chart of a project: the one of a plugin that replaces Redmine's while it
  # is active, otherwise Redmine's
  def _project_gantt_chart_path(project, *)
    if AdditionalsPlugin.active_gantt?
      project_gantt_chart_path(project, *)
    else
      project_gantt_path(project, *)
    end
  end

  def _dashboards_path(project, *)
    if project
      project_dashboards_path(project, *)
    else
      dashboards_path(*)
    end
  end

  def _dashboard_path(project, *)
    if project
      project_dashboard_path(project, *)
    else
      dashboard_path(*)
    end
  end

  def _dashboard_async_blocks_path(project, *)
    if project
      project_dashboard_async_blocks_path(project, *)
    else
      dashboard_async_blocks_path(*)
    end
  end

  def _edit_dashboard_path(project, *)
    if project
      edit_project_dashboard_path(project, *)
    else
      edit_dashboard_path(*)
    end
  end

  def _new_dashboard_path(project, *)
    if project
      new_project_dashboard_path(project, *)
    else
      new_dashboard_path(*)
    end
  end

  def _update_layout_setting_dashboard_path(project, *)
    if project
      update_layout_setting_project_dashboard_path(project, *)
    else
      update_layout_setting_dashboard_path(*)
    end
  end

  def _chart_summary_dashboard_path(project, *)
    if project
      chart_summary_project_dashboard_path(project, *)
    else
      chart_summary_dashboard_path(*)
    end
  end

  def _add_block_dashboard_path(project, *)
    if project
      add_block_project_dashboard_path(project, *)
    else
      add_block_dashboard_path(*)
    end
  end

  def _remove_block_dashboard_path(project, *)
    if project
      remove_block_project_dashboard_path(project, *)
    else
      remove_block_dashboard_path(*)
    end
  end

  def _order_blocks_dashboard_path(project, *)
    if project
      order_blocks_project_dashboard_path(project, *)
    else
      order_blocks_dashboard_path(*)
    end
  end

  def dashboard_link_path(project, dashboard, **)
    dashboard_page_path(project, dashboard.dashboard_type, dashboard_id: dashboard.id, **)
  end

  # The page that shows the dashboards of the type, the home page for project
  # dashboards without a project
  def dashboard_page_path(project, dashboard_type, **)
    case dashboard_type
    when DashboardContentProject::TYPE_NAME
      project ? project_path(project, **) : home_path(**)
    when DashboardContentWelcome::TYPE_NAME
      home_path(**)
    else
      send("DashboardContent#{dashboard_type.delete_suffix 'Dashboard'}::ROUTE_HELPER".constantize, **)
    end
  end
end
