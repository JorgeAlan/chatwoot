# == Schema Information
#
# Table name: plane_integrations
#
#  id                 :bigint           not null, primary key
#  api_key            :text             not null
#  default_project_id :string
#  plane_base_url     :string           not null
#  webhook_secret     :text             not null
#  workspace_slug     :string           not null
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  account_id         :integer          not null
#
# Indexes
#
#  index_plane_integrations_on_account_id  (account_id) UNIQUE
#
class PlaneIntegration < ApplicationRecord
  belongs_to :account
  has_many :plane_conversation_links, primary_key: :account_id, foreign_key: :account_id, inverse_of: :account

  encrypts :api_key if Chatwoot.encryption_configured?
  encrypts :webhook_secret if Chatwoot.encryption_configured?

  validates :account_id, presence: true, uniqueness: true
  validates :plane_base_url, :workspace_slug, :api_key, :webhook_secret, presence: true

  before_validation :normalize_fields

  def connected?
    api_key.present? && webhook_secret.present? && workspace_slug.present? && plane_base_url.present?
  end

  private

  def normalize_fields
    self.plane_base_url = plane_base_url.to_s.strip.sub(%r{/+\z}, '')
    self.workspace_slug = workspace_slug.to_s.strip
    self.default_project_id = default_project_id.to_s.strip.presence
  end
end
