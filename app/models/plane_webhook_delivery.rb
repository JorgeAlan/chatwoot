# == Schema Information
#
# Table name: plane_webhook_deliveries
#
#  id          :bigint           not null, primary key
#  delivery_id :string           not null
#  event_name  :string
#  received_at :datetime         not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#
# Indexes
#
#  index_plane_webhook_deliveries_on_delivery_id  (delivery_id) UNIQUE
#
class PlaneWebhookDelivery < ApplicationRecord
  validates :delivery_id, presence: true, uniqueness: true
end
