# frozen_string_literal: true

module AdditionalsProjectsHelper
  # Title of the project overview, other plugins add to it (e.g. an icon)
  def project_overview_name(project, dashboard = nil)
    dashboard_page_title l(:label_overview), dashboard, project
  end
end
