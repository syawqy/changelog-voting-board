# frozen_string_literal: true

class Release < ApplicationRecord
  belongs_to :project

  validates :tag, presence: true

  scope :newest_first, -> { order(published_at: :desc, id: :desc) }
end
