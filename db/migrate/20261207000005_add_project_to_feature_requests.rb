# frozen_string_literal: true

class AddProjectToFeatureRequests < ActiveRecord::Migration[8.1]
  def change
    add_reference :feature_requests, :project, null: true, foreign_key: true
    FeatureRequest.reset_column_information
    Project.order(:id).first&.then { |project| FeatureRequest.update_all(project_id: project.id) }
    change_column_null :feature_requests, :project_id, false
  end
end
