class AirtableWebhooksController < ApplicationController
  skip_before_action :verify_authenticity_token
  skip_before_action :require_authentication
  skip_before_action :redirect_new_users_to_welcome

  WEBHOOK_SECRET = ENV["AIRTABLE_WEBHOOK_SECRET"]
  BASE_ID = "appsTAwyYsRzZ0mCo"
  TABLE_ID = "tblPGFASW87UmyWfM"
  PHONE_FIELD_ID = "fldUADeW8sBXoweuZ"
  SLACK_ID_FIELD_ID = "fldM9otBfoXtfU5oK"

  def phone_updated
    unless valid_webhook_request?
      Rails.logger.warn "[AirtableWebhook] Invalid webhook secret"
      return head :unauthorized
    end

    payload = JSON.parse(request.body.read) rescue {}
    Rails.logger.info "[AirtableWebhook] Received phone update webhook"

    result = process_webhook_payload(payload)

    render json: result, status: result[:status] == "error" ? :unprocessable_entity : :ok
  end

  private

  def valid_webhook_request?
    return false if WEBHOOK_SECRET.blank?

    provided_secret = request.headers["X-Airtable-Webhook-Secret"] ||
                      request.headers["Authorization"]&.sub(/^Bearer\s+/, "") ||
                      params[:secret]

    ActiveSupport::SecurityUtils.secure_compare(provided_secret.to_s, WEBHOOK_SECRET.to_s)
  end

  def process_webhook_payload(payload)
    slack_id = payload["slack_id"]

    unless slack_id.is_a?(String) && slack_id.match?(/\A[A-Z0-9]+\z/)
      Rails.logger.warn "[AirtableWebhook] Missing or invalid slack_id in payload"
      return { status: "error", message: "No valid slack_id provided" }
    end

    user = User.find_by(slack_id: slack_id)
    unless user
      Rails.logger.warn "[AirtableWebhook] User not found for slack_id: #{slack_id}"
      return { status: "error", message: "User not found for slack_id: #{slack_id}" }
    end

    if user.ruby_unlocked
      Rails.logger.info "[AirtableWebhook] Ruby already unlocked for user #{user.id} (#{slack_id})"
      return { status: "ok", message: "Ruby already unlocked", user_id: user.id, slack_id: slack_id }
    end

    unless verify_phone_in_airtable(slack_id)
      Rails.logger.warn "[AirtableWebhook] Phone not verified in Airtable for slack_id: #{slack_id}"
      return { status: "error", message: "Phone number not found in Airtable for this user" }
    end

    user.update!(ruby_unlocked: true)
    Rails.logger.info "[AirtableWebhook] Unlocked ruby for user #{user.id} (#{slack_id})"
    { status: "ok", message: "Ruby unlocked successfully", user_id: user.id, slack_id: slack_id }
  end

  def verify_phone_in_airtable(slack_id)
    return false unless ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"].present?

    table = Norairrecord.table(
      ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"],
      BASE_ID,
      TABLE_ID
    )

    records = table.all(filter: "{#{SLACK_ID_FIELD_ID}} = '#{slack_id}'")
    record = records.first
    return false unless record

    phone_value = record[PHONE_FIELD_ID]
    phone_value.present?
  rescue => e
    Rails.logger.error "[AirtableWebhook] Failed to verify phone in Airtable: #{e.message}"
    false
  end
end
