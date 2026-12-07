# frozen_string_literal: true

class FeatureRequest < ApplicationRecord
  belongs_to :project
  has_many :votes, dependent: :destroy

  validates :title, presence: true, length: { maximum: 140 }
  validates :description, length: { maximum: 2_000 }, allow_blank: true

  scope :by_popularity, -> { order(votes_count: :desc, created_at: :asc) }
end
