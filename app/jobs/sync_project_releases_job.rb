# frozen_string_literal: true

# Periodic background sync. Runs for every project, then reschedules itself
# RESCHEDULE_AFTER later (a self-perpetuating chain instead of a cron entry,
# so the whole schedule lives in the database via Solid Queue).
class SyncProjectReleasesJob < ApplicationJob
  queue_as :default

  RESCHEDULE_AFTER = 15.minutes

  def perform(project_id = nil)
    scope = project_id ? Project.where(id: project_id) : Project.all
    scope.each { |project| GithubReleaseSyncService.new(project).call }

    self.class.set(wait_until: RESCHEDULE_AFTER.from_now).perform_later
  end
end
