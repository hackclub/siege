class SyncUsersToAirtableJob < ApplicationJob
  queue_as :default

  BASE_ID = "appsTAwyYsRzZ0mCo"
  TABLE_ID = "tblPGFASW87UmyWfM"

  # Use Airtable field IDs (robust to column renames)
  FIELD_IDS = {
    slack_id: "fldM9otBfoXtfU5oK",
    slack_display_name: "fldq4IVWZ832rZ597",
    email: "fldGgg3KqpvkTT6v6",
    first_name: "fldat6WKVzX9dVR7r",
    last_name: "fldTm9OCOgVjdzkWt",
    shipping_name: "fldmhOTqoTjv8I1mw",
    status: "fldcfiq07qhuDyXoJ",
    birthday: "fldbVYS6xgDGUjwxo",
    line_one: "fldalRymmPkG8rMaG",
    line_two: "fldJTSzMC3YEZzhNi",
    city: "fld9jJVxKMnfxK42D",
    postcode: "fldZZ7xACLXKHNbaH",
    state: "fldCUSE9LP6OOFb0A",
    country: "fldBP2ZpMhDlsj6x8",
    main_device: "fldkEhLR46RkIkEcD",
    upgrades: "fldyVz8nlXDfBvoZD",
    unfulfilled_physical_items: "fldGiBqzVVHXeBWQF",
    unfulfilled_digital_items: "fldqmHotTFl5d1tyO",
    normal_expansion_cards: "fldFWAcovkucEig81",
    fancy_expansion_cards: "fld9syDH1J32RyCJs"
  }

  MAIN_DEVICE_MAPPING = {
    "framework_12" => "Framework 12",
    "framework_13" => "Framework Mainboard",
    "ipad_mini" => "iPad Mini",
    "oneplus_pad_2" => "OnePlus Pad 2",
    "galaxy_tab_s10_fe" => "Galaxy Tab S10 FE+",
    "laptop_grant_base" => "Laptop Grant"
  }

  WEEK_FIELD_IDS = {
    1 => "fldQDnJtJzO2gnh0G",
    2 => "fldyhbGPSoFXvXDdm",
    3 => "fldUejqdtaF3UaLWN",
    4 => "fld2xCAGO6FWyqAzp",
    5 => "fldkYd395xnp48RSG",
    6 => "fldSDIujhSUbkiqGC",
    7 => "fld52cu6XiV49PXRJ",
    8 => "fldH30PpkOF7qvcsA",
    9 => "fldmyX4dN0sxnoOA8",
    10 => "fldcmj4mCKxgFNMlu",
    11 => "fldODSAJ6WYAOAx0F",
    12 => "fldUSxccan5KFyfSS",
    13 => "fldY2FvWWxoHEUeRR",
    14 => "fldOO166yZz48yH8j"
  }

  WEEK_SHIPPED_FIELD_IDS = {
    1 => "fldOYsDK3UVCyl8JI",
    2 => "fldDBpyaMJjByzWzk",
    3 => "fldrQkxMY5vc1CbIJ",
    4 => "fldw0kYQgVu3sXDIY",
    5 => "fldns1UNvMDZDWgmk",
    6 => "fldvcfXPTfJcXkQD5",
    7 => "fldtm8XSvMTCc1NHQ",
    8 => "fldUIqL1UrUBVj3Gj",
    9 => "fldoajbjHuVqJH9QR",
    10 => "fldZI5SoZ7ThxQe49",
    11 => "fldNLOPE6oJPjsMAk",
    12 => "fldE0dTtfE4ebdfpx",
    13 => "fldynEHm1XyWMgjUZ",
    14 => "fldgtuWuO2JipVVbD"
  }

  WEEK_GOAL_FIELD_IDS = {
    1 => "fldLkkxx2Ry8FOI6Y",
    2 => "fldQEKG4tjILiEApg",
    3 => "fldUtqFCeOUMo2PbW",
    4 => "fld67tXlq3fLBPvZt",
    5 => "fld6aFvK08HQVOssR",
    6 => "fldGyHu6QPSXdEEb9",
    7 => "fldHv3qQ7govJxmLc",
    8 => "fldQuNuhVIdy5scdD",
    9 => "fldAHWU5YfBYA8Sra",
    10 => "fldqVcE0zoCXh17xD",
    11 => "fldlOlhwCKvGwpTsa",
    12 => "fldXyrSn32LmZE2r2",
    13 => "fld6jMCtZyj6c8UVj",
    14 => "fldJj12lEEgAmQ8TS"
  }

  def perform
    Rails.logger.info "[SyncUsersToAirtableJob] Starting"

    unless ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"].present?
      Rails.logger.error "[SyncUsersToAirtableJob] Missing UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"
      return
    end

    # Cache existing Airtable records by Slack ID for upsert behavior
    existing_by_slack_id = fetch_existing_records_indexed_by_slack_id

    to_create = []
    to_update = []

    User.find_each(batch_size: 200) do |user|
      fields = build_fields_for_user(user)
      slack_id_value = fields[FIELD_IDS[:slack_id]]
      next if slack_id_value.blank?

      if (existing = existing_by_slack_id[slack_id_value])
        # Prepare update payload using record id and fields
        to_update << existing.tap { |rec| fields.each { |k, v| rec[k] = v } }
      else
        to_create << fields
      end
    rescue => e
      Rails.logger.error "[SyncUsersToAirtableJob] Failed to prepare user #{user.id}: #{e.message}"
    end

    # Batch operations to reduce API calls; process in small slices with rate-limit backoff
    to_create.each_slice(10) do |slice|
      with_rate_limit_retry(operation: "batch_create", count: slice.size) do
        records = slice.map { |fields| table.new(fields) }
        table.batch_create(records)
      end
      # stay under 5 rps cap
      sleep 0.25
    end

    to_update.each_slice(10) do |slice|
      with_rate_limit_retry(operation: "batch_update", count: slice.size) do
        table.batch_update(slice)
      end
      # stay under 5 rps cap
      sleep 0.25
    end

    Rails.logger.info "[SyncUsersToAirtableJob] Completed"
  rescue => e
    Rails.logger.error "[SyncUsersToAirtableJob] Job error: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    raise e
  end

  private

  def table
    @table ||= Norairrecord.table(
      ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"],
      BASE_ID,
      TABLE_ID
    )
  end

  def fetch_existing_records_indexed_by_slack_id
    index = {}
    begin
      # Fetch all records in batches (Norairrecord handles pagination internally on .all)
      records = with_rate_limit_retry(operation: "fetch_all") { table.all }
      Rails.logger.info "[SyncUsersToAirtableJob] Fetched #{records.size} existing records from Airtable"
      records.each do |rec|
        # Norairrecord returns fields keyed by field name, not ID
        slack_id_value = rec.fields["Slack ID"]
        if slack_id_value.present?
          index[slack_id_value] = rec
        end
      end
      Rails.logger.info "[SyncUsersToAirtableJob] Indexed #{index.size} records by slack_id"
    rescue => e
      Rails.logger.error "[SyncUsersToAirtableJob] Failed to fetch existing records: #{e.message}"
      Rails.logger.error e.backtrace.first(5).join("\n")
    end
    index
  end

  def build_fields_for_user(user)
    helpers = ApplicationController.helpers
    address = user.address

    fields = {}
    fields[FIELD_IDS[:slack_id]] = user.slack_id
    fields[FIELD_IDS[:slack_display_name]] = user.display_name.presence || user.name
    fields[FIELD_IDS[:email]] = user.email
    fields[FIELD_IDS[:status]] = user.status

    if address
      fields[FIELD_IDS[:first_name]] = address.first_name
      fields[FIELD_IDS[:last_name]] = address.last_name
      fields[FIELD_IDS[:shipping_name]] = address.shipping_name
      fields[FIELD_IDS[:birthday]] = address.birthday&.iso8601
      fields[FIELD_IDS[:line_one]] = address.line_one
      fields[FIELD_IDS[:line_two]] = address.line_two
      fields[FIELD_IDS[:city]] = address.city
      fields[FIELD_IDS[:postcode]] = address.postcode
      fields[FIELD_IDS[:state]] = address.state
      fields[FIELD_IDS[:country]] = address.human_country || address.country
    else
      # Ensure keys exist even if address is missing
      [ :first_name, :last_name, :shipping_name, :birthday, :line_one, :line_two, :city, :postcode, :state, :country ].each do |key|
        fields[FIELD_IDS[key]] = nil
      end
    end

    # Weekly times (hours, one decimal)
    (1..14).each do |week_num|
      range = helpers.week_date_range(week_num)
      hours = 0.0
      if range
        week_start_date = Date.parse(range[0])
        week_end_date = Date.parse(range[1])
        projects = user.projects.where(created_at: week_start_date.beginning_of_day..week_end_date.end_of_day)
        seconds = helpers.user_hackatime_time_for_projects(user, projects, range)
        hours = (seconds / 3600.0).round(1)
        hours = 0.0 if hours.negative?
      end
      fields[WEEK_FIELD_IDS[week_num]] = hours
    end

    # Weekly shipped status (boolean)
    (1..14).each do |week_num|
      range = helpers.week_date_range(week_num)
      shipped = false
      if range
        week_start_date = Date.parse(range[0])
        week_end_date = Date.parse(range[1])
        # Check if user has any projects past building phase in this week
        shipped = user.projects
          .where(created_at: week_start_date.beginning_of_day..week_end_date.end_of_day)
          .where(status: ['submitted', 'pending_voting', 'waiting_on_review', 'finished'])
          .exists?
      end
      fields[WEEK_SHIPPED_FIELD_IDS[week_num]] = shipped
    end

    # Weekly goal (effective hour goal for each week)
    (1..14).each do |week_num|
      user_week = user.user_weeks.find_by(week: week_num)
      goal = if user_week
        user_week.effective_hour_goal.to_f
      else
        # Default goal: 9 hours for week 5, 10 hours for all other weeks
        week_num == 5 ? 9.0 : 10.0
      end
      fields[WEEK_GOAL_FIELD_IDS[week_num]] = goal.round(1)
    end

    # Main device
    fields[FIELD_IDS[:main_device]] = main_device_for_user(user)

    # Upgrades (comma-separated list of device upgrades)
    fields[FIELD_IDS[:upgrades]] = upgrades_for_user(user)

    # Unfulfilled physical and digital items
    fields[FIELD_IDS[:unfulfilled_physical_items]] = unfulfilled_physical_items_for_user(user)
    fields[FIELD_IDS[:unfulfilled_digital_items]] = unfulfilled_digital_items_for_user(user)

    # Expansion cards
    expansion_card_counts = expansion_cards_for_user(user)
    fields[FIELD_IDS[:normal_expansion_cards]] = expansion_card_counts[:normal]
    fields[FIELD_IDS[:fancy_expansion_cards]] = expansion_card_counts[:fancy]

    fields
  end

  def main_device_for_user(user)
    return nil if user.main_device.blank?

    # Check if user has upgraded to Framework 13 or 16
    if user.main_device == "framework_12"
      # Check by ID and title for legacy compatibility
      has_fw16 = user_has_purchase?(user, "framework_16_upgrade_12")
      has_fw13 = user_has_purchase?(user, "framework_13_upgrade")
      
      if has_fw16
        return "Framework 16"
      elsif has_fw13
        return "Framework 13"
      end
    end

    MAIN_DEVICE_MAPPING[user.main_device]
  end

  def upgrades_for_user(user)
    tech_tree_data = load_tech_tree_data
    if tech_tree_data.nil?
      Rails.logger.warn "[SyncUsersToAirtableJob] tech_tree_data.json not found or empty"
      return nil
    end

    # Build lookup tables for both IDs and titles (for legacy purchases)
    id_to_title = {}
    title_to_title = {}
    tech_tree_data.each do |_category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |_branch_name, branch_items|
        branch_items.each do |_direction, item|
          next unless item.is_a?(Hash) && item["id"] && item["title"]
          id_to_title[item["id"]] = item["title"]
          title_to_title[item["title"]] = item["title"]
        end
      end
    end

    # Search for purchases by both ID and title (legacy compatibility)
    all_searchable_names = id_to_title.keys + title_to_title.keys
    if all_searchable_names.empty?
      Rails.logger.warn "[SyncUsersToAirtableJob] No tech tree items found in config"
      return nil
    end

    # Count purchases by item_name
    purchase_counts = user.shop_purchases
      .where(item_name: all_searchable_names)
      .group(:item_name)
      .count

    return nil if purchase_counts.empty?

    # Map to titles with counts (handle both ID and title lookups)
    # Group by title to combine counts for same item purchased by ID and title
    title_counts = Hash.new(0)
    purchase_counts.each do |item_name, count|
      title = id_to_title[item_name] || title_to_title[item_name]
      title_counts[title] += count if title
    end

    # Format as "Nx Title" for multiple purchases, or just "Title" for single
    upgrade_strings = title_counts.map do |title, count|
      count > 1 ? "#{count}x #{title}" : title
    end

    upgrade_strings.join(", ")
  end

  def load_tech_tree_data
    @tech_tree_data ||= begin
      path = Rails.root.join("config", "tech_tree_data.json")
      JSON.parse(File.read(path)) if File.exist?(path)
    end
  end

  # Build lookup tables for ID <-> title mapping (memoized)
  def tech_tree_lookups
    @tech_tree_lookups ||= begin
      tech_tree_data = load_tech_tree_data
      return { id_to_title: {}, title_to_id: {} } if tech_tree_data.nil?

      id_to_title = {}
      title_to_id = {}
      tech_tree_data.each do |_category_name, category_data|
        next unless category_data["branches"]

        category_data["branches"].each do |_branch_name, branch_items|
          branch_items.each do |_direction, item|
            next unless item.is_a?(Hash) && item["id"] && item["title"]
            id_to_title[item["id"]] = item["title"]
            title_to_id[item["title"]] = item["id"]
          end
        end
      end

      { id_to_title: id_to_title, title_to_id: title_to_id }
    end
  end

  # Check if user has purchased an item by ID (also checks title for legacy)
  def user_has_purchase?(user, item_id)
    lookups = tech_tree_lookups
    title = lookups[:id_to_title][item_id]
    search_names = [item_id, title].compact
    user.shop_purchases.exists?(item_name: search_names)
  end

  # Debug helper to check what purchases a user has for an item
  def debug_user_purchases(user, item_id)
    lookups = tech_tree_lookups
    title = lookups[:id_to_title][item_id]
    search_names = [item_id, title].compact
    purchases = user.shop_purchases.where(item_name: search_names).pluck(:item_name)
    Rails.logger.info "[SyncUsersToAirtableJob] User #{user.id} purchases for #{item_id}: #{purchases.inspect}"
    purchases
  end

  # Count purchases for an item by ID (also checks title for legacy)
  def user_purchase_count(user, item_id)
    lookups = tech_tree_lookups
    title = lookups[:id_to_title][item_id]
    search_names = [item_id, title].compact
    user.shop_purchases.where(item_name: search_names).count
  end

  def extract_upgrade_item_ids(tech_tree_data)
    item_ids = []
    tech_tree_data.each do |_category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |_branch_name, branch_items|
        branch_items.each do |_direction, item|
          next unless item.is_a?(Hash) && item["id"]
          item_ids << item["id"]
        end
      end
    end
    item_ids.uniq
  end

  def upgrade_title_for(item_id, tech_tree_data)
    tech_tree_data.each do |_category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |_branch_name, branch_items|
        branch_items.each do |_direction, item|
          next unless item.is_a?(Hash)
          return item["title"] if item["id"] == item_id
        end
      end
    end
    nil
  end

  def unfulfilled_physical_items_for_user(user)
    # Get physical item names that are not digital
    physical_item_names = PhysicalItem.where(digital: false).pluck(:name)

    # Get unfulfilled purchases matching physical items, excluding time travelling mercenaries
    physical_items = user.shop_purchases
      .where(fulfilled: false)
      .where(item_name: physical_item_names)
      .where.not(item_name: "Time travelling mercenary")
      .pluck(:item_name)

    # Get unfulfilled mystereeple shop items
    mystereeple_items = user.shop_purchases
      .where(fulfilled: false)
      .where.not(mystereeple_shop_item_id: nil)
      .includes(:mystereeple_shop_item)
      .map { |p| p.mystereeple_shop_item&.name }
      .compact

    items = physical_items + mystereeple_items
    return nil if items.empty?

    # Convert to human-readable names (PhysicalItem names are already readable,
    # but tech tree items need title lookup)
    readable_items = items.map { |item| item_to_human_readable(item) }
    readable_items.join(", ")
  end

  def unfulfilled_digital_items_for_user(user)
    # Get physical item names that are digital
    digital_item_names = PhysicalItem.where(digital: true).pluck(:name)

    # Get unfulfilled purchases matching digital items, excluding time travelling mercenaries
    items = user.shop_purchases
      .where(fulfilled: false)
      .where(item_name: digital_item_names)
      .where.not(item_name: "Time travelling mercenary")
      .pluck(:item_name)

    return nil if items.empty?

    # Convert to human-readable names
    readable_items = items.map { |item| item_to_human_readable(item) }
    readable_items.join(", ")
  end

  def item_to_human_readable(item_name)
    lookups = tech_tree_lookups
    # Check if it's an ID -> return title
    if lookups[:id_to_title][item_name]
      return lookups[:id_to_title][item_name]
    end
    # Check if it's already a title -> return as-is
    if lookups[:title_to_id][item_name]
      return item_name
    end
    # Not a tech tree item, return as-is
    item_name
  end

  def expansion_cards_for_user(user)
    # Count USB expansion cards purchased (framework_12 and framework_13 mainboard branches)
    # Use helper to check by both ID and title for legacy compatibility
    usb_expansion_cards = user_purchase_count(user, "expansion_card_12") +
                          user_purchase_count(user, "expansion_card_13")

    # Count fancy expansion cards purchased (framework_12 and framework_13 mainboard branches)
    fancy_expansion_cards = user_purchase_count(user, "fancy_expansion_card_12") +
                            user_purchase_count(user, "fancy_expansion_card_13")

    # Normal = 4 (base) + USB bought - fancy bought
    normal_count = 4 + usb_expansion_cards - fancy_expansion_cards
    normal_count = [normal_count, 0].max

    {
      normal: normal_count,
      fancy: fancy_expansion_cards
    }
  end

  def with_rate_limit_retry(max_attempts: 6, base_sleep: 1.0, jitter: 0.5, operation: nil, count: nil)
    attempt = 0
    begin
      attempt += 1
      return yield
    rescue => e
      if rate_limit_error?(e) && attempt < max_attempts
        wait = rate_limit_wait_seconds(e)
        if wait
          Rails.logger.warn "[SyncUsersToAirtableJob] 429 rate limit on #{operation || 'operation'}#{" (#{count})" if count}: sleeping #{wait}s"
          sleep wait
        else
          sleep_seconds = (base_sleep * (2 ** (attempt - 1))) + rand * jitter
          Rails.logger.warn "[SyncUsersToAirtableJob] Throttled on #{operation || 'operation'}#{" (#{count})" if count}: attempt #{attempt}/#{max_attempts}, sleeping #{sleep_seconds.round(2)}s"
          sleep sleep_seconds
        end
        retry
      end
      Rails.logger.error "[SyncUsersToAirtableJob] #{operation || 'operation'} failed: #{e.message}"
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


