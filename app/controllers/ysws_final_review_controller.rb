class YswsFinalReviewController < ApplicationController
  before_action :require_super_admin

  AIRTABLE_FIELD_IDS = {
    code_url: "fld9BIrlDRnjVL6Ui",
    playable_url: "fldPrLiLa12h50Pfy",
    first_name: "fldaQ63WIIhwzJkzv",
    last_name: "fldrz5U1lHDLNgsIH",
    email: "fldYCGOtjaGdTkmzR",
    screenshot: "fldCUW9JyeauwmyLZ",
    description: "fldIFFkfSli8AFMbD",
    slack_username: "fld9TiRu0JTKaqCbA",
    hours_estimate: "fldoOwpxxFpwu49lF",
    override_hours: "fldvLn9Rh9X9To51y",
    override_justification: "fldkai7CLWixkJlc2",
    final_review_done: "fldjNYrepYGAMOk0g",
    squashed_into: "fldrkZCq0fYzyVNo9",
    created_at: "fld8ATO6GCzth5mtw",
    address_line_1: "fldDtPb8zPM4CZS2s",
    address_line_2: "fldgduLK4ImVTE4Ro",
    city: "fldQoWAVX33mOdLrz",
    state: "fldYeXjXlNueOhoLw",
    country: "fldSDMKS7YLgmAs07",
    zip: "fld00PyO4JOklsDxj",
    birthday: "fldKVDqNLSfo4rI6z"
  }.freeze

  PII_FIELDS = %w[first_name last_name email slack_username address_line_1 address_line_2 city state country zip birthday].freeze

  SOUTH_ASIA_COUNTRIES = %w[IN PK BD NP LK BT MV AF].freeze
  MIDDLE_EAST_COUNTRIES = %w[SA AE QA KW BH OM YE IQ IR JO LB SY IL PS TR EG].freeze

  def index
    # Render the page shell immediately; JS will fetch the first record client-side
    @record = nil
    @duplicates = []
    @total_unreviewed = nil
  end

  def fetch_record
    record_id = params[:id]
    skip_count = ActiveModel::Type::Boolean.new.cast(params[:skip_count])
    progressive = ActiveModel::Type::Boolean.new.cast(params[:progressive])

    if record_id == "next" && progressive
      result = check_next_batch
      if result[:found]
        render json: {
          success: true,
          record: result[:record],
          checked: result[:checked],
          remaining: result[:remaining],
          queue_total: result[:queue_total]
        }
      else
        render json: {
          success: false,
          still_searching: result[:remaining] > 0,
          checked: result[:checked],
          remaining: result[:remaining],
          queue_total: result[:queue_total]
        }
      end
      return
    end

    if record_id == "next"
      record = fetch_next_unreviewed_record
    else
      record = fetch_record_by_id(record_id)
    end

    if record
      duplicates = find_duplicates(record)
      response = {
        success: true,
        record: record,
        duplicates: duplicates
      }
      response[:total_unreviewed] = count_unreviewed_records unless skip_count
      render json: response
    else
      render json: { success: false, error: "No more records to review" }
    end
  end

  def update_record
    record_id = params[:id]
    skip_next = ActiveModel::Type::Boolean.new.cast(params[:skip_next])
    skip_count = ActiveModel::Type::Boolean.new.cast(params[:skip_count])

    fields_to_update = {}
    
    fields_to_update["Playable URL"] = params[:playable_url] if params[:playable_url].present?
    fields_to_update["Code URL"] = params[:code_url] if params[:code_url].present?
    fields_to_update["Optional - Override Hours Spent"] = params[:override_hours].to_f if params[:override_hours].present? && params[:override_hours].to_s.strip != ""
    fields_to_update["Optional - Override Hours Spent Justification"] = params[:override_justification] if params[:override_justification].present?
    fields_to_update["Final review done?"] = true

    result = update_airtable_record(record_id, fields_to_update)

    if result[:success]
      response = { success: true, message: "Record updated successfully" }
      
      unless skip_next
        next_record = fetch_next_unreviewed_record
        response[:next_record] = next_record
        response[:duplicates] = next_record ? find_duplicates(next_record) : []
      end
      
      response[:total_unreviewed] = count_unreviewed_records unless skip_count
      
      render json: response
    else
      render json: { success: false, error: result[:error] }
    end
  end

  def squash_records
    primary_record_id = params[:primary_id]
    duplicate_ids = params[:duplicate_ids] || []

    return render json: { success: false, error: "No primary record specified" } unless primary_record_id.present?
    return render json: { success: false, error: "No duplicates to squash" } if duplicate_ids.empty?

    primary_fields = {
      "Optional - Override Hours Spent" => params[:combined_override_hours].to_f,
      "Optional - Override Hours Spent Justification" => params[:combined_justification],
      "Final review done?" => true
    }
    primary_fields["Playable URL"] = params[:playable_url] if params[:playable_url].present?
    primary_fields["Code URL"] = params[:code_url] if params[:code_url].present?
    primary_fields["Description"] = params[:combined_description] if params[:combined_description].present?

    primary_result = update_airtable_record(primary_record_id, primary_fields)

    unless primary_result[:success]
      return render json: { success: false, error: "Failed to update primary record: #{primary_result[:error]}" }
    end

    dup_fields = {
      "Squashed into" => [ primary_record_id ],
      "Final review done?" => true,
      "Optional - Override Hours Spent" => 0
    }

    # Run duplicate updates, next record fetch, and count all in parallel
    dup_threads = duplicate_ids.map { |dup_id| Thread.new { [dup_id, update_airtable_record(dup_id, dup_fields)] } }
    next_record_thread = Thread.new { fetch_next_unreviewed_record }
    count_thread = Thread.new { count_unreviewed_records }

    failed_updates = dup_threads.filter_map { |t| id, result = t.value; id unless result[:success] }
    next_record = next_record_thread.value
    total_unreviewed = count_thread.value

    render json: {
      success: true,
      message: failed_updates.any? ? "Squashed with #{failed_updates.length} failed updates" : "Successfully squashed #{duplicate_ids.length + 1} records",
      failed_ids: failed_updates.presence,
      next_record: next_record,
      duplicates: next_record ? find_duplicates(next_record) : [],
      total_unreviewed: total_unreviewed
    }
  end

  def github_commits
    code_url = params[:code_url]
    
    match = code_url&.match(%r{github\.com[/:]([\w-]+)/([\w.-]+?)(?:\.git)?(?:/|$)})
    unless match
      render json: { error: 'Invalid GitHub URL' }, status: :bad_request
      return
    end
    
    owner = match[1]
    repo = match[2].gsub(/\.git$/, '')
    
    siege_start = Date.parse(Rails.application.credentials.event[:start_date].to_s)
    today = Date.current
    
    cache_key = "ysws_github_commits_v3:#{owner}:#{repo}:#{siege_start}:#{today}"
    
    cached_data = Rails.cache.read(cache_key)
    if cached_data
      render json: cached_data
      return
    end
    
    base_url = ENV['GH_PROXY_API_KEY'].present? ? 'https://gh-proxy.hackclub.com/gh' : 'https://api.github.com'
    headers = ENV['GH_PROXY_API_KEY'].present? ? { 'X-API-Key' => ENV['GH_PROXY_API_KEY'] } : {}
    
    begin
      http = Net::HTTP.new(URI(base_url).host, URI(base_url).port)
      http.use_ssl = true
      http.read_timeout = 15
      http.open_timeout = 5
      
      uri = URI("#{base_url}/repos/#{owner}/#{repo}/commits?since=#{siege_start.iso8601}&per_page=100")
      request = Net::HTTP::Get.new(uri)
      headers.each { |k, v| request[k] = v }
      request['Accept'] = 'application/vnd.github+json'
      
      response = http.request(request)
      unless response.is_a?(Net::HTTPSuccess)
        render json: { error: "GitHub API error: #{response.code}" }, status: :service_unavailable
        return
      end
      
      commits = JSON.parse(response.body)
      
      before_siege_count = 0
      begin
        count_uri = URI("#{base_url}/repos/#{owner}/#{repo}/commits?until=#{siege_start.iso8601}&per_page=1")
        count_request = Net::HTTP::Get.new(count_uri)
        headers.each { |k, v| count_request[k] = v }
        count_request['Accept'] = 'application/vnd.github+json'
        count_response = http.request(count_request)
        
        if count_response.is_a?(Net::HTTPSuccess)
          link_header = count_response['Link']
          if link_header && link_header.include?('rel="last"')
            last_match = link_header.match(/page=(\d+)>; rel="last"/)
            before_siege_count = last_match ? last_match[1].to_i : JSON.parse(count_response.body).length
          else
            before_siege_count = JSON.parse(count_response.body).length
          end
        end
      rescue
        before_siege_count = 0
      end
      
      bump_pattern = /^Bump\s+[\w@\/-]+\s+from\s+[\d.]+\s+to\s+[\d.]+/i
      stats_fetched = 0
      
      formatted_commits = commits.map do |commit|
        message = commit.dig('commit', 'author', 'date')
        message_first_line = commit.dig('commit', 'message')&.split("\n")&.first
        is_version_bump = bump_pattern.match?(message_first_line || '')
        
        stats = nil
        if !is_version_bump && stats_fetched < 30
          begin
            stats_uri = URI("#{base_url}/repos/#{owner}/#{repo}/commits/#{commit['sha']}")
            stats_request = Net::HTTP::Get.new(stats_uri)
            headers.each { |k, v| stats_request[k] = v }
            stats_request['Accept'] = 'application/vnd.github+json'
            stats_response = http.request(stats_request)
            if stats_response.is_a?(Net::HTTPSuccess)
              commit_data = JSON.parse(stats_response.body)
              stats = commit_data['stats']
              stats_fetched += 1
            end
          rescue
            # Skip stats on error
          end
        end
        
        {
          sha: commit['sha'],
          date: commit.dig('commit', 'author', 'date'),
          message: message_first_line,
          author: commit.dig('commit', 'author', 'name'),
          additions: stats&.dig('additions'),
          deletions: stats&.dig('deletions')
        }
      end
      
      result = {
        commits: formatted_commits,
        before_siege_count: before_siege_count,
        siege_start: siege_start.iso8601,
        total_since_siege: commits.length
      }
      
      Rails.cache.write(cache_key, result, expires_in: 4.hours)
      
      render json: result
    rescue => e
      Rails.logger.error "GitHub commits fetch error: #{e.message}"
      render json: { error: e.message }, status: :internal_server_error
    end
  end

  private

  def require_super_admin
    unless current_user&.super_admin?
      redirect_to root_path, alert: "You don't have permission to access this page."
    end
  end

  def airtable_credentials
    @airtable_credentials ||= {
      api_key: Rails.application.credentials.dig(:airtable, :api_key),
      base_id: Rails.application.credentials.dig(:airtable, :base_id),
      table_id: Rails.application.credentials.dig(:airtable, :table_id) || "Projects"
    }
  end

  def normalize_url(url)
    return nil if url.blank?
    
    normalized = url.to_s.downcase.strip
    normalized = normalized.sub(/^https?:\/\//, '')
    normalized = normalized.sub(/^www\./, '')
    normalized = normalized.chomp('/')
    normalized
  end

  def find_duplicates(record)
    return [] unless record[:playable_url].present? || record[:code_url].present?

    all_records = fetch_all_records_for_duplicate_check
    return [] if all_records.empty?

    normalized_playable = normalize_url(record[:playable_url])
    normalized_code = normalize_url(record[:code_url])

    duplicates = []

    all_records.each do |other|
      next if other[:id] == record[:id]
      next if other[:squashed_into].present?

      other_playable = normalize_url(other[:playable_url])
      other_code = normalize_url(other[:code_url])

      playable_match = normalized_playable.present? && other_playable.present? && normalized_playable == other_playable
      code_match = normalized_code.present? && other_code.present? && normalized_code == other_code

      next unless playable_match || code_match

      match_type = if playable_match && code_match
        "full"
      elsif playable_match
        "playable_only"
      else
        "code_only"
      end

      pii_differences = []
      PII_FIELDS.each do |field|
        record_value = record[field.to_sym]
        other_value = other[field.to_sym]
        
        if record_value.to_s.strip.downcase != other_value.to_s.strip.downcase
          pii_differences << {
            field: field,
            primary_value: record_value,
            duplicate_value: other_value
          }
        end
      end

      duplicates << other.merge(
        match_type: match_type,
        pii_differences: pii_differences
      )
    end

    duplicates.sort_by { |d| d[:created_at] || "" }
  end

  def fetch_all_records_for_duplicate_check
    api_key = airtable_credentials[:api_key]
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]

    return [] unless api_key && base_id

    Rails.cache.fetch("ysws_all_records_for_duplicate_check:#{base_id}:#{table_id}:v1", expires_in: 5.minutes) do
      fields_param = [
        "First Name", "Last Name", "Email", "Slack Username",
        "Playable URL", "Code URL", "Hours estimate", "Description",
        "Optional - Override Hours Spent", "Optional - Override Hours Spent Justification",
        "Squashed into", "Created at",
        "Address (Line 1)", "Address (Line 2)", "City", "State / Province", "Country", "ZIP / Postal Code", "Birthday"
      ].map { |f| "fields[]=#{URI.encode_www_form_component(f)}" }.join("&")

      uri = URI("https://api.airtable.com/v0/#{base_id}/#{table_id}?#{fields_param}")
      
      all_records = []
      offset = nil
      
      loop do
        paginated_uri = offset ? URI("#{uri}&offset=#{offset}") : uri
        response = make_airtable_request(:get, paginated_uri)
        
        break unless response[:success]
        
        response[:data]["records"]&.each do |raw|
          all_records << format_record_for_duplicate(raw)
        end
        
        offset = response[:data]["offset"]
        break unless offset
      end
      
      all_records
    end
  end

  def format_record_for_duplicate(raw_record)
    fields = raw_record["fields"]
    
    {
      id: raw_record["id"],
      first_name: fields["First Name"],
      last_name: fields["Last Name"],
      full_name: [fields["First Name"], fields["Last Name"]].compact.join(" "),
      slack_username: fields["Slack Username"],
      email: fields["Email"],
      playable_url: fields["Playable URL"],
      code_url: fields["Code URL"],
      hours_estimate: fields["Hours estimate"],
      description: fields["Description"],
      override_hours: fields["Optional - Override Hours Spent"],
      override_justification: fields["Optional - Override Hours Spent Justification"],
      squashed_into: fields["Squashed into"],
      created_at: fields["Created at"],
      address_line_1: fields["Address (Line 1)"],
      address_line_2: fields["Address (Line 2)"],
      city: fields["City"],
      state: fields["State / Province"],
      country: fields["Country"],
      zip: fields["ZIP / Postal Code"],
      birthday: fields["Birthday"]
    }
  end

  def region_priority(country)
    return 0 if country.present? && SOUTH_ASIA_COUNTRIES.any? { |c| country.strip.casecmp?(c) }
    return 1 if country.present? && MIDDLE_EAST_COUNTRIES.any? { |c| country.strip.casecmp?(c) }
    2
  end

  def check_next_batch(batch_size: 5)
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]
    cache_key = "ysws_review_queue:#{base_id}:#{table_id}:v2"
    total_key = "ysws_review_queue_total:#{base_id}:#{table_id}:v2"

    queue = Rails.cache.read(cache_key)

    unless queue.present?
      queue = build_sorted_review_queue
      Rails.cache.write(cache_key, queue)
      Rails.cache.write(total_key, queue.length)
      # Return immediately with queue info so the client can show progress
      return { found: false, checked: 0, remaining: queue.length, queue_total: queue.length }
    end

    queue_total = Rails.cache.read(total_key) || queue.length
    batch = queue.shift(batch_size)
    Rails.cache.write(cache_key, queue)

    checked = 0
    threads = batch.map { |id| Thread.new { fetch_record_by_id(id) } }
    records = threads.map(&:value)

    records.each do |record|
      checked += 1
      next unless record
      next if record[:final_review_done] == true || record[:squashed_into].present?
      return { found: true, record: record, checked: checked, remaining: queue.length, queue_total: queue_total }
    end

    { found: false, checked: checked, remaining: queue.length, queue_total: queue_total }
  end

  def fetch_next_unreviewed_record
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]
    cache_key = "ysws_review_queue:#{base_id}:#{table_id}:v2"

    queue = Rails.cache.read(cache_key)

    if queue.present?
      # Fetch candidates in parallel batches to find the first valid one
      while queue.any?
        batch = queue.shift(5)
        Rails.cache.write(cache_key, queue)

        threads = batch.map do |candidate_id|
          Thread.new { fetch_record_by_id(candidate_id) }
        end
        records = threads.map(&:value)

        records.each do |record|
          next unless record
          next if record[:final_review_done] == true || record[:squashed_into].present?
          return record
        end
      end

      # Queue exhausted, fall through to rebuild
      Rails.cache.delete(cache_key)
    end

    # Build a fresh sorted queue
    queue_ids = build_sorted_review_queue
    return nil if queue_ids.empty?

    first_id = queue_ids.shift
    Rails.cache.write(cache_key, queue_ids)

    fetch_record_by_id(first_id)
  end

  def build_sorted_review_queue
    api_key = airtable_credentials[:api_key]
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]

    return [] unless api_key && base_id

    filter_formula = URI.encode_www_form_component("AND(NOT({Final review done?}), {Squashed into} = BLANK())")
    fields_param = "fields[]=#{URI.encode_www_form_component("Country")}"
    uri = URI("https://api.airtable.com/v0/#{base_id}/#{table_id}?filterByFormula=#{filter_formula}&#{fields_param}")

    all_records = []
    offset = nil

    loop do
      paginated_uri = offset ? URI("#{uri}&offset=#{offset}") : uri
      response = make_airtable_request(:get, paginated_uri)

      break unless response[:success]

      response[:data]["records"]&.each do |raw|
        all_records << { id: raw["id"], country: raw.dig("fields", "Country") }
      end

      offset = response[:data]["offset"]
      break unless offset
    end

    all_records.sort_by { |r| region_priority(r[:country]) }.map { |r| r[:id] }
  end


  def fetch_record_by_id(record_id)
    api_key = airtable_credentials[:api_key]
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]

    return nil unless api_key && base_id

    uri = URI("https://api.airtable.com/v0/#{base_id}/#{table_id}/#{record_id}")
    
    response = make_airtable_request(:get, uri)
    
    if response[:success]
      format_record(response[:data])
    else
      nil
    end
  end

  def count_unreviewed_records
    api_key = airtable_credentials[:api_key]
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]

    return 0 unless api_key && base_id

    Rails.cache.fetch("ysws_unreviewed_count:#{base_id}:#{table_id}:v1", expires_in: 60.seconds) do
      filter_formula = URI.encode_www_form_component("AND(NOT({Final review done?}), {Squashed into} = BLANK())")
      uri = URI("https://api.airtable.com/v0/#{base_id}/#{table_id}?filterByFormula=#{filter_formula}&fields%5B%5D=First%20Name")
      
      count = 0
      offset = nil
      
      loop do
        paginated_uri = offset ? URI("#{uri}&offset=#{offset}") : uri
        response = make_airtable_request(:get, paginated_uri)
        
        break unless response[:success]
        
        count += response[:data]["records"]&.length || 0
        offset = response[:data]["offset"]
        
        break unless offset
      end
      
      count
    end
  end

  def invalidate_count_cache
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]
    Rails.cache.delete("ysws_unreviewed_count:#{base_id}:#{table_id}:v1")
    # Don't delete the review queue here — records are popped from it as they're served,
    # and record_reviewed_or_squashed? validates before returning
  end

  def update_airtable_record(record_id, fields)
    api_key = airtable_credentials[:api_key]
    base_id = airtable_credentials[:base_id]
    table_id = airtable_credentials[:table_id]

    return { success: false, error: "Airtable credentials not configured" } unless api_key && base_id

    uri = URI("https://api.airtable.com/v0/#{base_id}/#{table_id}/#{record_id}")
    
    response = make_airtable_request(:patch, uri, { fields: fields })
    
    if response[:success]
      invalidate_count_cache
      { success: true }
    else
      { success: false, error: response[:error] }
    end
  end

  def make_airtable_request(method, uri, body = nil)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 30

    request = case method
    when :get
      Net::HTTP::Get.new(uri)
    when :patch
      Net::HTTP::Patch.new(uri)
    when :post
      Net::HTTP::Post.new(uri)
    end

    request["Authorization"] = "Bearer #{airtable_credentials[:api_key]}"
    request["Content-Type"] = "application/json"
    request.body = body.to_json if body

    response = http.request(request)

    if response.is_a?(Net::HTTPSuccess)
      { success: true, data: JSON.parse(response.body) }
    else
      Rails.logger.error "Airtable API error: #{method.upcase} #{uri} - #{response.code} - #{response.body}"
      { success: false, error: "HTTP #{response.code}: #{response.body}" }
    end
  rescue => e
    Rails.logger.error "Airtable request error: #{e.message}"
    { success: false, error: e.message }
  end

  def format_record(raw_record)
    fields = raw_record["fields"]
    
    screenshot_url = nil
    if fields["Screenshot"]&.any?
      screenshot_data = fields["Screenshot"].first
      screenshot_url = screenshot_data["thumbnails"]&.dig("large", "url") || screenshot_data["url"]
    end

    {
      id: raw_record["id"],
      first_name: fields["First Name"],
      last_name: fields["Last Name"],
      full_name: [fields["First Name"], fields["Last Name"]].compact.join(" "),
      slack_username: fields["Slack Username"],
      email: fields["Email"],
      screenshot_url: screenshot_url,
      description: fields["Description"],
      playable_url: fields["Playable URL"],
      code_url: fields["Code URL"],
      hours_estimate: fields["Hours estimate"],
      override_hours: fields["Optional - Override Hours Spent"],
      override_justification: fields["Optional - Override Hours Spent Justification"],
      created_at: fields["Created at"],
      address_line_1: fields["Address (Line 1)"],
      address_line_2: fields["Address (Line 2)"],
      city: fields["City"],
      state: fields["State / Province"],
      country: fields["Country"],
      zip: fields["ZIP / Postal Code"],
      birthday: fields["Birthday"],
      final_review_done: fields["Final review done?"],
      squashed_into: fields["Squashed into"]
    }
  end
end
