# frozen_string_literal: true

# Seed data so a fresh checkout shows something immediately:
# one real project (rails/rails) plus a few starter feature requests.
project = Project.find_or_create_by!(full_name: "rails/rails")

if project.releases.empty?
  SyncProjectReleasesJob.perform_later(project.id)
  puts "Queued the first background sync for #{project.full_name}."
end

[
  { title: "Dark mode for the board",
    description: "A prefers-color-scheme aware palette would make late-night changelog browsing nicer." },
  { title: "Webhook-driven instant sync",
    description: "Trigger a sync from a GitHub release webhook instead of waiting for the 15-minute poll." },
  { title: "Export a project changelog as Markdown",
    description: "Download the synced releases of a project as a single CHANGELOG.md file." }
].each do |attributes|
  project.feature_requests.find_or_create_by!(title: attributes[:title]) do |feature_request|
    feature_request.description = attributes[:description]
  end
end

puts "Seeded #{Project.count} project(s) and #{FeatureRequest.count} feature request(s)."
