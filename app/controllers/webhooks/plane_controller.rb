class Webhooks::PlaneController < ActionController::API
  def events
    payload = parse_payload
    event_name = "#{payload[:event]}.#{payload[:action]}"
    return head :accepted unless processable_event?(payload)

    matched_integrations = integrations_with_valid_signature(payload)
    return head :unauthorized if matched_integrations.empty?

    delivery_id = request.headers['X-Plane-Delivery'].presence || request.headers['X-Request-Id'].presence || SecureRandom.uuid
    return head :ok if duplicate_delivery?(delivery_id, event_name)

    process_payload(payload, matched_integrations)
    head :ok
  rescue JSON::ParserError
    head :bad_request
  rescue StandardError => e
    Rails.logger.error("Plane webhook processing failed: #{e.message}")
    head :internal_server_error
  end

  private

  def parse_payload
    JSON.parse(request_payload).with_indifferent_access
  end

  def request_payload
    @request_payload ||= request.body.read
  end

  def processable_event?(payload)
    payload[:event] == 'issue' && %w[update updated created].include?(payload[:action].to_s)
  end

  def duplicate_delivery?(delivery_id, event_name)
    PlaneWebhookDelivery.create!(
      delivery_id: delivery_id,
      event_name: event_name,
      received_at: Time.current
    )
    false
  rescue ActiveRecord::RecordNotUnique
    true
  end

  def integrations_with_valid_signature(payload)
    signature_header = request.headers['X-Plane-Signature'].presence || request.headers['X-Plane-Signature-256'].presence
    return [] if signature_header.blank?

    work_item_id = payload.dig(:data, :id).to_s.presence

    candidate_integrations = PlaneIntegration.where.not(webhook_secret: [nil, ''])
    if work_item_id.present?
      linked_integrations = candidate_integrations.joins(:plane_conversation_links).where(plane_conversation_links: { work_item_id: work_item_id }).distinct
      candidate_integrations = linked_integrations if linked_integrations.exists?
    end

    signature = extract_signature(signature_header)
    candidate_integrations.select { |integration| valid_signature?(integration.webhook_secret, signature) }
  end

  def extract_signature(raw_signature)
    value = raw_signature.to_s.strip
    return value.split('=', 2).last if value.start_with?('sha256=')
    return value.split(':', 2).last if value.start_with?('sha256:')

    value
  end

  def valid_signature?(secret, provided_signature)
    return false if secret.blank? || provided_signature.blank?

    signatures = [hmac_signature(secret, request_payload)]
    python_style_payload = python_style_signature_payload
    signatures << hmac_signature(secret, python_style_payload) if python_style_payload.present?

    signatures.uniq.any? do |computed|
      next false unless computed.bytesize == provided_signature.bytesize

      ActiveSupport::SecurityUtils.secure_compare(computed, provided_signature)
    end
  end

  def hmac_signature(secret, payload)
    OpenSSL::HMAC.hexdigest('SHA256', secret, payload.to_s)
  end

  # Plane currently signs json.dumps(payload) while sending the HTTP body with
  # requests' json serializer. Support both representations.
  def python_style_signature_payload
    parsed_payload = JSON.parse(request_payload)
    to_python_style_json(parsed_payload)
  rescue JSON::ParserError
    nil
  end

  def to_python_style_json(value)
    case value
    when Hash
      '{' + value.map { |key, nested| "#{JSON.generate(key.to_s, ascii_only: true)}: #{to_python_style_json(nested)}" }.join(', ') + '}'
    when Array
      '[' + value.map { |nested| to_python_style_json(nested) }.join(', ') + ']'
    when String
      JSON.generate(value, ascii_only: true)
    when Numeric
      value.to_s
    when TrueClass
      'true'
    when FalseClass
      'false'
    when NilClass
      'null'
    else
      JSON.generate(value.to_s, ascii_only: true)
    end
  end

  def process_payload(payload, integrations)
    data = payload[:data].presence || {}
    work_item_id = data[:id].to_s
    return if work_item_id.blank?

    allowed_account_ids = integrations.map(&:account_id)
    links = PlaneConversationLink.where(work_item_id: work_item_id, account_id: allowed_account_ids)
    links.find_each do |link|
      process_link_update(link, data)
    end
  end

  def process_link_update(link, data)
    previous_state_group = link.state_group

    link.assign_attributes(
      work_item_title: work_item_title_from(data) || link.work_item_title,
      state_id: state_id_from(data) || link.state_id,
      state_group: normalize_state_group(state_group_from(data)) || link.state_group,
      state_name: state_name_from(data) || link.state_name
    )
    link.save! if link.changed?

    create_completion_note_and_reopen(link, previous_state_group) if moved_to_completed?(previous_state_group, link.state_group, link.state_name)
  end

  def moved_to_completed?(previous_state_group, new_state_group, new_state_name)
    was_completed = completed_state?(previous_state_group, nil)
    is_completed = completed_state?(new_state_group, new_state_name)
    !was_completed && is_completed
  end

  def completed_state?(state_group, state_name)
    return true if state_group.to_s.downcase == 'completed'

    state_name.to_s.downcase.match?(/done|closed|resolved|complete/)
  end

  def create_completion_note_and_reopen(link, previous_state_group)
    note = "🚀 Ingeniería marcó [#{link.work_item_reference}] como RESUELTO en Plane. Por favor, avísale al cliente."
    conversation = link.conversation
    return unless conversation

    conversation.messages.create!(
      account_id: conversation.account_id,
      inbox_id: conversation.inbox_id,
      message_type: :outgoing,
      content: note,
      private: true
    )
    conversation.open! if conversation.snoozed?

    Rails.logger.info(
      "Plane webhook completed work item synced for conversation=#{conversation.display_id} work_item=#{link.work_item_reference} previous_group=#{previous_state_group}"
    )
  rescue StandardError => e
    Rails.logger.error("Plane webhook completion side-effect failed: #{e.message}")
  end

  def work_item_title_from(data)
    data[:name].presence || data[:title].presence
  end

  def state_id_from(data)
    data[:state_id].presence || data.dig(:state, :id).presence || data.dig(:state_detail, :id).presence
  end

  def state_group_from(data)
    data[:state_group].presence || data.dig(:state, :group).presence || data.dig(:state_detail, :group).presence
  end

  def state_name_from(data)
    data[:state_name].presence || data.dig(:state, :name).presence || data.dig(:state_detail, :name).presence
  end

  def normalize_state_group(value)
    normalized = value.to_s.downcase
    %w[backlog unstarted started completed cancelled].include?(normalized) ? normalized : nil
  end
end
