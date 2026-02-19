class Api::V1::Accounts::Integrations::PlaneController < Api::V1::Accounts::BaseController
  before_action :fetch_plane_integration, except: [:create]
  before_action :check_admin_authorization?, only: [:create, :destroy]
  before_action :ensure_connected!, only: [:projects, :states, :search_work_items, :create_work_item, :link_work_item]
  before_action :fetch_conversation, only: [:create_work_item, :link_work_item, :linked_work_item, :unlink_work_item]

  rescue_from Integrations::Plane::Client::RequestError, with: :handle_plane_error

  def show
    render json: integration_payload
  end

  def create
    integration = Current.account.plane_integration || Current.account.build_plane_integration
    integration.assign_attributes(config_updatable_attributes)

    # Keep existing secrets unless a new value is explicitly provided.
    integration.api_key = permitted_config_params[:api_key].to_s.strip if permitted_config_params.key?(:api_key)
    integration.webhook_secret = permitted_config_params[:webhook_secret].to_s.strip if permitted_config_params.key?(:webhook_secret)

    if integration.save
      @plane_integration = integration
      render json: integration_payload, status: :ok
    else
      render json: { errors: integration.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    @plane_integration&.destroy!
    head :ok
  end

  def projects
    render json: plane_client.list_projects, status: :ok
  end

  def states
    render json: plane_client.list_states(params[:project_id]), status: :ok
  end

  def search_work_items
    if params[:q].blank?
      render json: { error: 'Specify search string with parameter q' }, status: :unprocessable_entity
      return
    end

    render json: plane_client.search_work_items(params[:project_id], params[:q]), status: :ok
  end

  def linked_work_item
    link = Current.account.plane_conversation_links.find_by(conversation_id: @conversation.id)
    render json: (link ? serialize_link(link) : nil), status: :ok
  end

  def create_work_item
    project_id = params[:project_id].presence || @plane_integration.default_project_id
    if project_id.blank?
      render json: { error: 'project_id is required' }, status: :unprocessable_entity
      return
    end

    title = params[:title].presence || suggested_title
    description_source = params[:description_override].presence || latest_inbound_message

    work_item = plane_client.create_work_item(
      project_id,
      {
        name: title,
        description_html: build_description_html(description_source),
        state: params[:state_id].presence
      }.compact
    )

    link = upsert_link_from_work_item(work_item: work_item, conversation: @conversation, project_id: project_id)

    Plane::ActivityMessageService.new(
      conversation: @conversation,
      action_type: :work_item_created,
      work_item_data: { id: link.work_item_reference },
      user: Current.user
    ).perform

    render json: serialize_link(link), status: :ok
  end

  def link_work_item
    project_id = params[:project_id].presence || @plane_integration.default_project_id
    if project_id.blank?
      render json: { error: 'project_id is required' }, status: :unprocessable_entity
      return
    end

    work_item_id = params[:work_item_id].presence
    sequence_id = params[:sequence_id].presence

    if work_item_id.blank? && sequence_id.blank?
      render json: { error: 'Provide work_item_id or sequence_id' }, status: :unprocessable_entity
      return
    end

    work_item = if work_item_id.present?
                  plane_client.get_work_item(project_id, work_item_id)
                else
                  find_work_item_by_sequence(project_id, sequence_id)
                end

    if work_item.blank? || work_item[:id].blank?
      render json: { error: 'Work item not found' }, status: :not_found
      return
    end

    link = upsert_link_from_work_item(work_item: work_item, conversation: @conversation, project_id: project_id)

    Plane::ActivityMessageService.new(
      conversation: @conversation,
      action_type: :work_item_linked,
      work_item_data: { id: link.work_item_reference },
      user: Current.user
    ).perform

    render json: serialize_link(link), status: :ok
  end

  def unlink_work_item
    link = Current.account.plane_conversation_links.find_by(conversation_id: @conversation.id)
    if link
      work_item_reference = link.work_item_reference
      link.destroy!

      Plane::ActivityMessageService.new(
        conversation: @conversation,
        action_type: :work_item_unlinked,
        work_item_data: { id: work_item_reference },
        user: Current.user
      ).perform
    end

    head :ok
  end

  private

  def fetch_plane_integration
    @plane_integration ||= Current.account.plane_integration
  end

  def ensure_connected!
    return if @plane_integration.present?

    render json: { error: 'Plane integration is not configured' }, status: :unprocessable_entity
  end

  def plane_client
    @plane_client ||= Integrations::Plane::Client.new(integration: @plane_integration)
  end

  def fetch_conversation
    @conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])
  end

  def permitted_config_params
    params.permit(:plane_base_url, :workspace_slug, :api_key, :webhook_secret, :default_project_id)
  end

  def config_updatable_attributes
    attrs = {}
    attrs[:plane_base_url] = permitted_config_params[:plane_base_url].to_s.strip if permitted_config_params.key?(:plane_base_url)
    attrs[:workspace_slug] = permitted_config_params[:workspace_slug].to_s.strip if permitted_config_params.key?(:workspace_slug)
    attrs[:default_project_id] = permitted_config_params[:default_project_id].to_s.strip.presence if permitted_config_params.key?(:default_project_id)
    attrs
  end

  def integration_payload
    {
      enabled: @plane_integration&.connected? || false,
      plane_base_url: @plane_integration&.plane_base_url,
      workspace_slug: @plane_integration&.workspace_slug,
      default_project_id: @plane_integration&.default_project_id,
      api_key_configured: @plane_integration&.api_key.present? || false,
      webhook_secret_configured: @plane_integration&.webhook_secret.present? || false
    }
  end

  def suggested_title
    sender_name = @conversation.contact&.name.presence || 'Customer'
    "Conversation ##{@conversation.display_id} with #{sender_name}"
  end

  def latest_inbound_message
    @conversation.messages.incoming.where(private: false).order(created_at: :desc).pick(:content).to_s
  end

  def chatwoot_conversation_url
    "#{ENV.fetch('FRONTEND_URL', nil)}/app/accounts/#{Current.account.id}/conversations/#{@conversation.display_id}"
  end

  def build_description_html(source_text)
    contact = @conversation.contact
    agent_name = Current.user&.name.presence || 'N/A'

    [
      '<p><strong>Descripcion (cliente)</strong></p>',
      "<blockquote>#{ERB::Util.html_escape(source_text.presence || '(sin mensaje)')}</blockquote>",
      '<hr/>',
      '<p>🎧 <strong>Reportado via Soporte (Chatwoot)</strong></p>',
      '<ul>',
      "<li><strong>Cliente:</strong> #{ERB::Util.html_escape(contact&.name.presence || 'N/A')} (#{ERB::Util.html_escape(contact&.email.presence || 'sin email')})</li>",
      "<li><strong>Agente:</strong> #{ERB::Util.html_escape(agent_name)}</li>",
      "<li>🔗 <a href=\"#{ERB::Util.html_escape(chatwoot_conversation_url)}\" target=\"_blank\" rel=\"noreferrer\">Abrir transcripcion completa en Chatwoot ↗</a></li>",
      '</ul>'
    ].join
  end

  def find_work_item_by_sequence(project_id, sequence_id)
    results = plane_client.search_work_items(project_id, sequence_id)
    results.find { |item| item[:identifier].to_s.casecmp?(sequence_id.to_s) } || results.first
  end

  def upsert_link_from_work_item(work_item:, conversation:, project_id:)
    link = Current.account.plane_conversation_links.find_or_initialize_by(conversation_id: conversation.id)
    link.assign_attributes(
      plane_base_url: @plane_integration.plane_base_url,
      workspace_slug: @plane_integration.workspace_slug,
      project_id: work_item[:project_id].presence || project_id,
      project_identifier: work_item[:project_identifier],
      work_item_id: work_item[:id],
      work_item_sequence_id: work_item[:identifier].presence || work_item[:sequence_id],
      work_item_title: work_item[:name],
      state_id: work_item[:state_id],
      state_group: normalize_state_group(work_item[:state_group]),
      state_name: work_item[:state_name],
      linked_by_id: Current.user&.id
    )
    link.save!
    link
  end

  def normalize_state_group(value)
    allowed = %w[backlog unstarted started completed cancelled]
    normalized = value.to_s.strip.downcase
    allowed.include?(normalized) ? normalized : nil
  end

  def serialize_link(link)
    {
      id: link.id,
      project_id: link.project_id,
      project_identifier: link.project_identifier,
      work_item_id: link.work_item_id,
      identifier: link.work_item_reference,
      title: link.work_item_title,
      state_id: link.state_id,
      state_group: link.state_group,
      state_name: link.state_name,
      url: link.work_item_url
    }
  end

  def handle_plane_error(error)
    render json: { error: error.message }, status: :unprocessable_entity
  end
end
