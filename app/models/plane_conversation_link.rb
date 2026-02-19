# == Schema Information
#
# Table name: plane_conversation_links
#
#  id                    :bigint           not null, primary key
#  plane_base_url        :string           not null
#  project_id            :string           not null
#  project_identifier    :string
#  state_group           :string
#  state_id              :string
#  state_name            :string
#  work_item_id          :string           not null
#  work_item_sequence_id :string
#  work_item_title       :string
#  workspace_slug        :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  account_id            :integer          not null
#  conversation_id       :integer          not null
#  linked_by_id          :integer
#
# Indexes
#
#  idx_plane_links_account_conversation                         (account_id,conversation_id) UNIQUE
#  index_plane_conversation_links_on_work_item_id              (work_item_id)
#
class PlaneConversationLink < ApplicationRecord
  belongs_to :account
  belongs_to :conversation
  belongs_to :linked_by, class_name: 'User', optional: true

  validates :account_id, :conversation_id, :project_id, :work_item_id, :workspace_slug, :plane_base_url, presence: true
  validates :conversation_id, uniqueness: { scope: :account_id }

  def work_item_reference
    work_item_sequence_id.presence || work_item_id
  end

  def work_item_url
    normalized_base = plane_base_url.to_s.sub(%r{/+\z}, '')
    if project_identifier.present? && work_item_sequence_id.present?
      return "#{normalized_base}/#{workspace_slug}/projects/#{project_identifier}/issues/#{work_item_sequence_id}"
    end

    "#{normalized_base}/workspaces/#{workspace_slug}/projects/#{project_id}/issues/#{work_item_id}"
  end
end
