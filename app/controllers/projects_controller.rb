# frozen_string_literal: true

class ProjectsController < ApplicationController
  # GET /?repo=owner/name — the header form. Also serves GET / with no
  # parameters (falls back to the first project, creating rails/rails if the
  # database is empty).
  def show
    @project = resolve_project
    return if performed?

    redirect_to project_path(@project) if params[:repo].present? && params[:id].blank?

    @tab = params[:tab] == "features" ? "features" : "changelog"
    @releases = @project.releases.newest_first
    @feature_requests = @project.feature_requests.by_popularity
  end

  # POST /projects/:id/sync — the "Sync Now" button. Responds with Turbo
  # Streams so the page updates without a reload.
  def sync
    @project = Project.find(params[:id])
    result = GithubReleaseSyncService.new(@project).call

    render turbo_stream: [
      turbo_stream.replace("sync_status",
                          partial: "projects/sync_status",
                          locals: { project: @project, result: result }),
      turbo_stream.replace("releases_list",
                           partial: "projects/releases_list",
                           locals: { releases: @project.releases.newest_first })
    ]
  end

  private

  def resolve_project
    if params[:id].present?
      Project.find(params[:id])
    elsif params[:repo].present?
      find_or_add_project(params[:repo])
    else
      first_or_seed_project
    end
  end

  def find_or_add_project(name)
    normalized = name.to_s.strip
    existing = Project.find_by("LOWER(full_name) = ?", normalized.downcase)
    return existing if existing

    project = Project.create!(full_name: normalized)
    SyncProjectReleasesJob.perform_later(project.id)
    project
  rescue ActiveRecord::RecordInvalid => e
    redirect_to root_path, alert: e.message
    nil
  end

  def first_or_seed_project
    Project.alphabetical.first ||
      Project.create!(full_name: "rails/rails").tap do |project|
        SyncProjectReleasesJob.perform_later(project.id)
      end
  end
end
