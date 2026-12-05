# frozen_string_literal: true

module ApiExtensions
  # The message for new issues of a project, in the project and in the project list
  class AdditionalsProject < Base
    node 'projects/show', 'project', record: :@project
    node 'projects/index', 'projects/project', records: :@projects

    def add(api, project)
      api.active_new_ticket_message project.active_new_ticket_message
      return unless User.current.allowed_to? :edit_project, project

      api.enable_new_ticket_message project.enable_new_ticket_message
      api.new_ticket_message project.new_ticket_message
    end
  end
end
