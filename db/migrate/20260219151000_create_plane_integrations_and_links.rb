class CreatePlaneIntegrationsAndLinks < ActiveRecord::Migration[7.0]
  def change
    create_table :plane_integrations do |t|
      t.integer :account_id, null: false
      t.string :plane_base_url, null: false
      t.string :workspace_slug, null: false
      t.text :api_key, null: false
      t.text :webhook_secret, null: false
      t.string :default_project_id

      t.timestamps
    end

    add_index :plane_integrations, :account_id, unique: true
    add_foreign_key :plane_integrations, :accounts

    create_table :plane_conversation_links do |t|
      t.integer :account_id, null: false
      t.integer :conversation_id, null: false
      t.string :plane_base_url, null: false
      t.string :workspace_slug, null: false
      t.string :project_id, null: false
      t.string :project_identifier
      t.string :work_item_id, null: false
      t.string :work_item_sequence_id
      t.string :work_item_title
      t.string :state_id
      t.string :state_group
      t.string :state_name
      t.integer :linked_by_id

      t.timestamps
    end

    add_index :plane_conversation_links, [:account_id, :conversation_id], unique: true, name: 'idx_plane_links_account_conversation'
    add_index :plane_conversation_links, :work_item_id
    add_foreign_key :plane_conversation_links, :accounts
    add_foreign_key :plane_conversation_links, :conversations
    add_foreign_key :plane_conversation_links, :users, column: :linked_by_id

    create_table :plane_webhook_deliveries do |t|
      t.string :delivery_id, null: false
      t.string :event_name
      t.datetime :received_at, null: false, default: -> { 'CURRENT_TIMESTAMP' }

      t.timestamps
    end

    add_index :plane_webhook_deliveries, :delivery_id, unique: true
  end
end
