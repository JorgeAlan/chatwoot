class Plane::ActivityMessageService
  attr_reader :conversation, :action_type, :work_item_data, :user

  def initialize(conversation:, action_type:, user:, work_item_data: {})
    @conversation = conversation
    @action_type = action_type
    @work_item_data = work_item_data
    @user = user
  end

  def perform
    return unless conversation && work_item_data[:id] && user

    content = generate_activity_content
    return unless content

    ::Conversations::ActivityMessageJob.perform_later(conversation, activity_message_params(content))
  end

  private

  def generate_activity_content
    case action_type.to_sym
    when :work_item_created
      I18n.t('conversations.activity.plane.work_item_created', user_name: user.name, work_item_id: work_item_data[:id])
    when :work_item_linked
      I18n.t('conversations.activity.plane.work_item_linked', user_name: user.name, work_item_id: work_item_data[:id])
    when :work_item_unlinked
      I18n.t('conversations.activity.plane.work_item_unlinked', user_name: user.name, work_item_id: work_item_data[:id])
    end
  end

  def activity_message_params(content)
    {
      account_id: conversation.account_id,
      inbox_id: conversation.inbox_id,
      message_type: :activity,
      content: content
    }
  end
end
