class SyncPhoneRubyUnlockJob < ApplicationJob
  queue_as :default

  BASE_ID = "appsTAwyYsRzZ0mCo"
  TABLE_ID = "tblPGFASW87UmyWfM"

  FIELD_IDS = {
    slack_id: "fldM9otBfoXtfU5oK",
    phone: "fldUADeW8sBXoweuZ"
  }

  def perform
    unless ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"].present?
      Rails.logger.error "[SyncPhoneRubyUnlockJob] Missing UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"
      return
    end

    Rails.logger.info "[SyncPhoneRubyUnlockJob] Starting phone number sync for ruby unlock"

    records_with_phone = fetch_records_with_phone
    Rails.logger.info "[SyncPhoneRubyUnlockJob] Found #{records_with_phone.count} records with phone numbers"

    unlocked_count = 0
    records_with_phone.each do |record|
      slack_id = record[FIELD_IDS[:slack_id]]
      next if slack_id.blank?

      user = User.find_by(slack_id: slack_id)
      next unless user

      unless user.ruby_unlocked
        user.update!(ruby_unlocked: true)
        Rails.logger.info "[SyncPhoneRubyUnlockJob] Unlocked ruby for user #{user.id} (#{slack_id})"
        unlocked_count += 1
      end
    end

    Rails.logger.info "[SyncPhoneRubyUnlockJob] Completed - unlocked ruby for #{unlocked_count} users"
  end

  private

  def table
    @table ||= Norairrecord.table(
      ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"],
      BASE_ID,
      TABLE_ID
    )
  end

  def fetch_records_with_phone
    with_rate_limit_retry(operation: "fetch") do
      table.all(filter: "NOT({#{FIELD_IDS[:phone]}} = '')")
    end
  rescue => e
    Rails.logger.error "[SyncPhoneRubyUnlockJob] Failed to fetch records: #{e.message}"
    []
  end

  def with_rate_limit_retry(max_attempts: 6, base_sleep: 1.0, jitter: 0.5, operation: nil)
    attempt = 0
    begin
      attempt += 1
      return yield
    rescue => e
      if rate_limit_error?(e) && attempt < max_attempts
        wait = rate_limit_wait_seconds(e)
        if wait
          Rails.logger.warn "[SyncPhoneRubyUnlockJob] 429 rate limit on #{operation || 'operation'}: sleeping #{wait}s"
          sleep wait
        else
          sleep_seconds = (base_sleep * (2 ** (attempt - 1))) + rand * jitter
          Rails.logger.warn "[SyncPhoneRubyUnlockJob] Throttled on #{operation || 'operation'}: attempt #{attempt}/#{max_attempts}, sleeping #{sleep_seconds.round(2)}s"
          sleep sleep_seconds
        end
        retry
      end
      raise e
    end
  end

  def rate_limit_error?(error)
    message = error.message.to_s
    code = (error.respond_to?(:code) ? error.code.to_s : nil)
    message.match?(/rate limit|too many requests|429/i) || code == "429"
  end

  def rate_limit_wait_seconds(error)
    code = (error.respond_to?(:code) ? error.code.to_s : nil)
    return 30 if code == "429" || error.message.to_s.match?(/\b429\b/)
    nil
  end
end
