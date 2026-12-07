# frozen_string_literal: true

class Project < ApplicationRecord
  has_many :feature_requests, dependent: :destroy
  has_many :releases, dependent: :destroy

  validates :full_name, presence: true,
                        uniqueness: { case_sensitive: false },
                        format: { with: %r{\A[\w.-]+/[\w.-]+\z},
                                  message: "must look like owner/repository (e.g. rails/rails)" }

  scope :alphabetical, -> { order(:full_name) }

  def owner
    full_name.split("/").first
  end

  def repo
    full_name.split("/").last
  end

  def rate_limited?
    rate_limited_until.present? && rate_limited_until > Time.current
  end
end
