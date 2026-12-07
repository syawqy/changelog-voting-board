# frozen_string_literal: true

class FeatureRequestsController < ApplicationController
  def create
    @project = Project.find(feature_request_params[:project_id])
    @feature_request = @project.feature_requests.new(feature_request_params)

    respond_to do |format|
      if @feature_request.save
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.prepend("features_list",
                                 partial: "feature_requests/feature_request",
                                 locals: { feature_request: @feature_request, voted: false }),
            turbo_stream.remove("features_empty"),
            turbo_stream.replace("new_feature_request",
                                 partial: "feature_requests/form",
                                 locals: { feature_request: FeatureRequest.new, project: @project })
          ]
        end
        format.html { redirect_to root_path(tab: "features"), notice: "Feature request submitted." }
      else
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("new_feature_request",
                                                    partial: "feature_requests/form",
                                                    locals: { feature_request: @feature_request, project: @project })
        end
        format.html { redirect_to root_path(tab: "features"), alert: @feature_request.errors.first.message }
      end
    end
  end

  private

  def feature_request_params
    params.expect(feature_request: [ :title, :description, :project_id ])
  end
end
