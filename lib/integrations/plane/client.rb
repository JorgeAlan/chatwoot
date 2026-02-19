class Integrations::Plane::Client
  class RequestError < StandardError
    attr_reader :status, :response_body

    def initialize(message, status: nil, response_body: nil)
      @status = status
      @response_body = response_body
      super(message)
    end
  end

  DEFAULT_TIMEOUT_SECONDS = 8

  def initialize(integration:)
    @integration = integration
  end

  def list_projects
    records_from_response(request(:get, projects_path)).map do |project|
      {
        id: text_of(project[:id] || project['id']),
        name: text_of(project[:name] || project['name']),
        identifier: text_of(project[:identifier] || project['identifier'])
      }
    end
  end

  def list_states(project_id)
    records_from_response(request(:get, states_path(project_id))).map do |state|
      {
        id: text_of(state[:id] || state['id']),
        name: text_of(state[:name] || state['name']),
        group: text_of(state[:group] || state['group']),
        color: text_of(state[:color] || state['color'])
      }
    end
  end

  def create_work_item(project_id, payload)
    normalize_work_item(
      request(:post, work_items_path(project_id), body: payload)
    )
  end

  def get_work_item(project_id, work_item_id)
    normalize_work_item(
      request(:get, work_item_path(project_id, work_item_id))
    )
  end

  def search_work_items(project_id, query)
    records = records_from_response(
      request(
        :get,
        work_items_path(project_id),
        query: {
          search: query,
          q: query,
          limit: 20
        }
      )
    )

    normalized = records.map { |item| normalize_work_item(item) }
    return normalized if query.blank?

    term = query.to_s.downcase
    normalized.select do |item|
      item[:identifier].to_s.downcase.include?(term) ||
        item[:name].to_s.downcase.include?(term)
    end
  rescue RequestError
    # Some Plane deployments don't support search params. Fallback to a bounded project list.
    records = records_from_response(request(:get, work_items_path(project_id), query: { limit: 100 }))
    term = query.to_s.downcase
    records.map { |item| normalize_work_item(item) }.select do |item|
      item[:identifier].to_s.downcase.include?(term) ||
        item[:name].to_s.downcase.include?(term)
    end
  end

  private

  def text_of(value)
    value.to_s.presence
  end

  def request(method, path, body: nil, query: nil)
    response = HTTParty.public_send(
      method,
      "#{@integration.plane_base_url}#{path}",
      request_options(body: body, query: query)
    )

    parsed = parse_response(response)
    return parsed if response.success?

    raise RequestError.new(
      "Plane API request failed with #{response.code}",
      status: response.code,
      response_body: parsed
    )
  rescue Net::ReadTimeout, Net::OpenTimeout
    raise RequestError.new('Plane API request timed out')
  rescue SocketError => e
    raise RequestError.new("Plane API request failed: #{e.message}")
  end

  def request_options(body:, query:)
    options = {
      headers: {
        'X-API-Key' => @integration.api_key,
        'Content-Type' => 'application/json'
      },
      timeout: DEFAULT_TIMEOUT_SECONDS
    }
    options[:query] = query if query.present?
    options[:body] = body.to_json if body.present?
    options
  end

  def parse_response(response)
    body = response.body
    return {} if body.blank?

    JSON.parse(body).with_indifferent_access
  rescue JSON::ParserError
    { raw: body }
  end

  def records_from_response(response)
    return response if response.is_a?(Array)
    return [] unless response.is_a?(Hash)

    %i[results data work_items issues].each do |key|
      value = response[key]
      return value if value.is_a?(Array)
    end

    if response.key?(:data) && response[:data].is_a?(Hash)
      data = response[:data]
      return data.values.first if data.values.first.is_a?(Array)
    end

    response[:id].present? ? [response] : []
  end

  def normalize_work_item(payload)
    data = if payload.is_a?(Hash) && payload[:data].is_a?(Hash)
             payload[:data]
           else
             payload
           end
    data = data.with_indifferent_access if data.respond_to?(:with_indifferent_access)

    state = (data[:state].is_a?(Hash) ? data[:state] : {}).with_indifferent_access
    project = (data[:project].is_a?(Hash) ? data[:project] : {}).with_indifferent_access
    project_detail = (data[:project_detail].is_a?(Hash) ? data[:project_detail] : {}).with_indifferent_access

    project_identifier = text_of(
      project_detail[:identifier] ||
      data[:project_identifier] ||
      project[:identifier]
    )

    sequence = text_of(data[:identifier]) || derive_sequence(project_identifier, data[:sequence_id] || data[:sequenceId])

    {
      id: text_of(data[:id]),
      name: text_of(data[:name] || data[:title]),
      description_html: text_of(data[:description_html]),
      identifier: sequence,
      sequence_id: text_of(data[:sequence_id] || data[:sequenceId]),
      project_id: text_of(data[:project_id] || data[:projectId] || project[:id] || data[:project]),
      project_identifier: project_identifier,
      state_id: text_of(data[:state_id] || data[:stateId] || state[:id]),
      state_name: text_of(data[:state_name] || data[:stateName] || state[:name] || data.dig(:state_detail, :name)),
      state_group: text_of(data[:state_group] || data[:stateGroup] || state[:group] || data.dig(:state_detail, :group))
    }
  end

  def derive_sequence(project_identifier, sequence_id)
    sequence = text_of(sequence_id)
    return nil unless sequence.present?

    project_identifier.present? ? "#{project_identifier}-#{sequence}" : sequence
  end

  def projects_path
    "/api/v1/workspaces/#{@integration.workspace_slug}/projects/"
  end

  def states_path(project_id)
    "/api/v1/workspaces/#{@integration.workspace_slug}/projects/#{project_id}/states/"
  end

  def work_items_path(project_id)
    "/api/v1/workspaces/#{@integration.workspace_slug}/projects/#{project_id}/work-items/"
  end

  def work_item_path(project_id, work_item_id)
    "/api/v1/workspaces/#{@integration.workspace_slug}/projects/#{project_id}/work-items/#{work_item_id}/"
  end
end
