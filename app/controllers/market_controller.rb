class MarketController < ApplicationController
  before_action :require_authentication
  before_action :require_address, only: [ :purchase, :set_main_device ]
  before_action :check_market_enabled, except: [:user_coins]
  before_action :check_not_banned

  def index
    # Get user's purchase history to determine which one-time items to hide
    @purchased_one_time_items = current_user.shop_purchases
                                           .where(item_name: ShopPurchase.one_time_items)
                                           .pluck(:item_name)

    # Get purchasable cosmetics that haven't been purchased yet
    purchased_cosmetic_names = current_user.shop_purchases
                                          .where(item_name: Cosmetic.purchasable.pluck(:name))
                                          .pluck(:item_name)
    @purchasable_cosmetics = Cosmetic.purchasable
                                    .where.not(name: purchased_cosmetic_names)
                                    .includes(image_attachment: :blob)
    
    # Get all purchasable physical items (can be bought multiple times)
    @purchasable_physical_items = PhysicalItem.purchasable.includes(image_attachment: :blob)
    
    # Check if user is in supported region for regular tech tree
    @user_in_supported_region = user_in_supported_region?
  end

  def mercenary_price
    price = ShopPurchase.mercenary_price(current_user)
    count = ShopPurchase.weekly_purchases_count(current_user, "Mercenary")
    render json: { price: price, count: count }
  end

  def time_travelling_mercenary_data
    Rails.logger.info "[TIME TRAVEL ENDPOINT] Request from user #{current_user.id} (#{current_user.name})"
    quantity = ShopPurchase.time_travelling_mercenary_quantity(current_user)
    inventory_count = ShopPurchase.time_travelling_mercenary_inventory_count(current_user)
    Rails.logger.info "[TIME TRAVEL ENDPOINT] Returning quantity=#{quantity}, inventory_count=#{inventory_count}"
    render json: { quantity: quantity, inventory_count: inventory_count }
  end

  def user_coins
    render json: { coins: current_user.coins }
  end

  def purchase
    item_name = params[:item_name]
    coins_spent = params[:coins_spent].to_i

    # Validate the purchase
    case item_name
    when "Mercenary"
      unless ShopPurchase.can_purchase_mercenary?(current_user)
        render json: { success: false, error: "You've already purchased 10 mercenaries this week!" }
        return
      end
      coins_spent = ShopPurchase.mercenary_price(current_user)
    when "Time travelling mercenary"
      max_quantity = ShopPurchase.time_travelling_mercenary_quantity(current_user)
      if max_quantity == 0
        render json: { success: false, error: "You cannot purchase time travelling mercenaries!" }
        return
      end
      current_inventory = ShopPurchase.time_travelling_mercenary_inventory_count(current_user)
      if current_inventory >= max_quantity
        render json: { success: false, error: "You've already purchased the maximum time travelling mercenaries!" }
        return
      end
      coins_spent = 40
    when "Unlock Orange Meeple"
      if current_user.meeple&.unlocked_colors&.include?("orange")
        render json: { success: false, error: "You already have the orange meeple color!" }
        return
      end
      coins_spent = 50
    else
      # Check if it's a tech tree item
      tech_tree_item = get_tech_tree_item(item_name, current_user)
      if tech_tree_item
        # Fulfilled users cannot purchase tech tree items
        if current_user.fulfilled?
          render json: { success: false, error: "Your order has been fulfilled. You can no longer purchase device upgrades." }
          return
        end

        # Check purchase limits (static, dynamic, or infinite)
        purchased_count = current_user.shop_purchases.where(item_name: item_name).count
        
        if tech_tree_item[:dynamicMaxPurchases]
          # Dynamic purchase limit
          max_purchases = calculate_dynamic_max_purchases(tech_tree_item[:dynamicMaxPurchases], current_user)
          if purchased_count >= max_purchases
            render json: { success: false, error: "You've already purchased the maximum amount of this item! (#{purchased_count}/#{max_purchases})" }
            return
          end
        elsif tech_tree_item[:maxPurchases].nil?
          # Unlimited purchases (maxPurchases is null)
          # No purchase limit check needed
        elsif tech_tree_item[:maxPurchases] && tech_tree_item[:maxPurchases] > 1
          # Multi-purchase item with static limit
          if purchased_count >= tech_tree_item[:maxPurchases]
            render json: { success: false, error: "You've already purchased the maximum amount of this item!" }
            return
          end
        else
          # Default: Single purchase item (maxPurchases is 1)
          if purchased_count > 0
            render json: { success: false, error: "You already own this item!" }
            return
          end
        end

        # Check prerequisites for tech tree items
        if tech_tree_item[:requires]
          required_titles = tech_tree_item[:requires].split(",").map(&:strip)
          missing_items = required_titles.reject do |required_title|
            # The requires field uses titles, but purchases are stored by ID
            # So we need to find the ID for this required title and check both
            required_node = get_tech_tree_item(required_title, current_user)
            if required_node
              # Check if user has purchased this item (by ID or title for legacy)
              current_user.shop_purchases.exists?(item_name: required_node[:id]) ||
                current_user.shop_purchases.exists?(item_name: required_title)
            else
              # If we can't find the node, fall back to checking by title
              current_user.shop_purchases.exists?(item_name: required_title)
            end
          end

          if missing_items.any?
            error_message = if missing_items.size == 1
              "You must purchase #{missing_items.first} first!"
            else
              "You must purchase #{missing_items.join(' and ')} first!"
            end
            render json: { success: false, error: error_message }
            return
          end
        end

        coins_spent = tech_tree_item[:price]
      else
        # Check if it's a cosmetic
        cosmetic = Cosmetic.purchasable.find_by(name: item_name)
        if cosmetic
          # Check if user already purchased this cosmetic
          if current_user.shop_purchases.exists?(item_name: item_name)
            render json: { success: false, error: "You already own this cosmetic!" }
            return
          end
          coins_spent = cosmetic.cost
        else
          # Check if it's a physical item
          physical_item = PhysicalItem.purchasable.find_by(name: item_name)
          if physical_item
            # Physical items can be purchased multiple times, no purchase check needed
            coins_spent = physical_item.cost
          else
            render json: { success: false, error: "Unknown item!" }
            return
          end
        end
      end
    end

    # Use transaction with locking to prevent race conditions
    ActiveRecord::Base.transaction do
      current_user.lock!
      # Reload user to get latest coin balance
      current_user.reload

      # Check if user has enough coins (prevent user-driven negative balances)
      if current_user.coins < coins_spent
        render json: { success: false, error: "Not enough coins! You have #{current_user.coins} coins." }
        return
      end

      # Create the purchase record
      purchase = ShopPurchase.create!(
        user: current_user,
        item_name: item_name,
        coins_spent: coins_spent,
        purchased_at: Time.current,
        fulfilled: auto_fulfill?(item_name)
      )

      # Deduct coins from user
      current_user.update!(coins: current_user.coins - coins_spent)

      # Handle special item effects inside the same transaction
      case item_name
      when "Unlock Orange Meeple"
        current_user.meeple ||= current_user.build_meeple
        unlocked_colors = current_user.meeple.unlocked_colors || []
        unlocked_colors << "orange" unless unlocked_colors.include?("orange")
        current_user.meeple.update!(unlocked_colors: unlocked_colors)
      else
        # Check if it's a cosmetic and unlock it for the user's meeple
        cosmetic = Cosmetic.purchasable.find_by(name: item_name)
        if cosmetic
          current_user.meeple ||= current_user.create_meeple(color: "blue", cosmetics: [])
          current_user.meeple.unlock_cosmetic(cosmetic)
        end
      end
    end

    # Calculate remaining mercenary purchases for response
    remaining_mercenaries = 0
    if item_name == "Mercenary"
      purchased_this_week = ShopPurchase.weekly_purchases_count(current_user, "Mercenary")
      remaining_mercenaries = [ 0, 10 - purchased_this_week ].max
    end

    render json: {
      success: true,
      message: "Successfully purchased #{item_name}!",
      remaining_mercenaries: remaining_mercenaries
    }
  rescue => e
    Rails.logger.error "Purchase error: #{e.message}"
    render json: { success: false, error: "Purchase failed. Please try again." }
  end

  def set_main_device
    if current_user.fulfilled?
      render json: { success: false, error: "Your order has been fulfilled. You can no longer change your device." }
      return
    end

    device_id = params[:device_id]
    should_refund = params[:refund] == true || params[:refund] == "true"

    if should_refund
      refunded_coins = current_user.refund_tech_tree_purchases
      Rails.logger.info "Refunded #{refunded_coins} coins to user #{current_user.id}"
    end

    if current_user.set_main_device(device_id)
      render json: { success: true, message: "Main device updated successfully", refunded: should_refund }
    else
      render json: { success: false, error: "Invalid device selection" }
    end
  end

  def get_main_device
    render json: {
      main_device: current_user.main_device,
      main_device_name: current_user.main_device_name,
      has_main_device: current_user.has_main_device?
    }
  end

  def refund_item
    item_name = params[:item_name]

    # Find all purchases of this item for the current user
    purchases = current_user.shop_purchases.where(item_name: item_name)

    if purchases.empty?
      render json: { success: false, error: "No purchases found for this item" }
      return
    end

    # Calculate refund amount server-side (don't trust client)
    total_refund = purchases.sum(:coins_spent)

    # Use transaction with locking to prevent race conditions
    ActiveRecord::Base.transaction do
      current_user.lock!
      current_user.reload
      
      # Add coins back to user
      current_user.increment!(:coins, total_refund)

      # Delete all purchases of this item
      purchases.destroy_all

      # Sync user to Airtable after refund
      SyncUserToAirtableJob.perform_later(current_user.id)

      # Log refund action (differentiate between user and admin)
      action_text = can_access_admin? ? "Item refunded by admin" : "Item refunded (tech tree switch)"
      current_user.add_audit_log(
        action: action_text,
        actor: current_user,
        details: {
          "item_name" => item_name,
          "refund_amount" => total_refund,
          "previous_balance" => current_user.coins - total_refund,
          "new_balance" => current_user.coins
        }
      )
    end

    render json: { success: true, message: "Item refunded successfully", refund_amount: total_refund }
  end

  def user_purchases
    # Group purchases by item_name and sum coins_spent for refunds
    purchases_by_item = current_user.shop_purchases.group(:item_name).sum(:coins_spent)
    purchases_count = current_user.shop_purchases.group(:item_name).count

    purchases = purchases_by_item.map do |item_name, total_coins_spent|
      {
        item_name: item_name,
        quantity: purchases_count[item_name] || 0,
        total_coins_spent: total_coins_spent
      }
    end

    render json: { purchases: purchases }
  end

  def user_region_info
    render json: {
      in_supported_region: user_in_supported_region?,
      total_grant_amount: get_user_total_grant_amount
    }
  end

  def tech_tree_data
    tech_tree_data = JSON.parse(File.read(Rails.root.join("config", "tech_tree_data.json")))

    render json: tech_tree_data
  end

  private

  def require_admin_access
    unless can_access_admin?
      render json: { success: false, error: "Admin privileges required" }, status: :forbidden
    end
  end

  def check_market_enabled
    unless Flipper.enabled?(:market_enabled, current_user)
      redirect_to keep_path, alert: "The market is currently disabled."
    end
  end

  def auto_fulfill?(item_name)
    case item_name
    when "Mercenary", "Unlock Orange Meeple"
      true
    when "Time travelling mercenary"
      false # Keep as unfulfilled by default
    else
      # Check if it's a tech tree item
      tech_tree_item = get_tech_tree_item(item_name, current_user)
      if tech_tree_item
        true # Tech tree items are auto-fulfilled
      else
        # Check if it's a cosmetic
        cosmetic = Cosmetic.purchasable.find_by(name: item_name)
        if cosmetic.present?
          true
        else
          # Check if it's a physical item - these are NOT auto-fulfilled
          physical_item = PhysicalItem.purchasable.find_by(name: item_name)
          physical_item.present? ? false : false
        end
      end
    end
  end

  def get_tech_tree_item(item_name, user = nil)
    # Load from JSON file instead of hardcoded hash
    tech_tree_data = JSON.parse(File.read(Rails.root.join("config", "tech_tree_data.json")))

    # If user has a main device, search specifically in that device's branch first
    if user&.main_device
      tech_tree_data.each do |category_name, category_data|
        next unless category_data["branches"]
        
        # Check if the user's main device exists in this category's branches
        if category_data["branches"][user.main_device]
          category_data["branches"][user.main_device].each do |direction, item|
            # Match by ID (preferred) or title (legacy compatibility)
            if item["id"] == item_name || item["title"] == item_name
              max_p = item.key?("maxPurchases") ? item["maxPurchases"] : 1
              return {
                id: item["id"],
                title: item["title"],
                price: item["price"] || 0,
                maxPurchases: max_p,
                dynamicMaxPurchases: item["dynamicMaxPurchases"],
                requires: item["requires"]
              }.compact
            end
          end
        end
      end
    end

    # Fallback: Search through all categories and devices to find the item
    tech_tree_data.each do |category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |device_name, device_branches|
        # Skip if we already checked this device above (optimization)
        next if user&.main_device && device_name == user.main_device

        device_branches.each do |direction, item|
          # Match by ID (preferred) or title (legacy compatibility)
          if item["id"] == item_name || item["title"] == item_name
            max_p = item.key?("maxPurchases") ? item["maxPurchases"] : 1
            return {
              id: item["id"],
              title: item["title"],
              price: item["price"] || 0,
              maxPurchases: max_p,
              dynamicMaxPurchases: item["dynamicMaxPurchases"],
              requires: item["requires"]
            }.compact
          end
        end
      end
    end

    nil
  end

  def calculate_dynamic_max_purchases(dynamic_formula, user)
    return nil unless dynamic_formula

    # Parse the dynamic formula (e.g., "USB Expansion Card + 4")
    match = dynamic_formula.match(/^(.+)\s*\+\s*(\d+)$/)
    return nil unless match

    base_item_title = match[1].strip
    additional_count = match[2].to_i

    # The formula uses titles, but purchases are stored by ID
    # So we need to find the ID for this base item and check both
    base_node = get_tech_tree_item(base_item_title, user)
    if base_node
      base_purchases = user.shop_purchases.where(item_name: base_node[:id]).count +
                       user.shop_purchases.where(item_name: base_item_title).count
    else
      base_purchases = user.shop_purchases.where(item_name: base_item_title).count
    end
    
    base_purchases + additional_count
  end

  def user_in_supported_region?
    return false unless current_user.address&.country

    # List of supported country codes (ISO 3166-1 alpha-2)
    supported_countries = %w[
      US CA GB DE FR IE NL AT AU IT ES BE TW PL DK SE FI GR EE LV LT LU MT CY SI HR PT SK HU BG RO CZ
    ]

    supported_countries.include?(current_user.address.country)
  end



  def get_user_total_grant_amount
    base_amount = 650
    grant_purchases = current_user.shop_purchases.where(
      item_name: [ "+$10 Grant", "+$50 Grant", "+$100 Grant" ]
    )

    additional_amount = grant_purchases.sum do |purchase|
      case purchase.item_name
      when "+$10 Grant"
        10
      when "+$50 Grant"
        50
      when "+$100 Grant"
        100
      else
        0
      end
    end

    base_amount + additional_amount
  end

  def multiply_prices_by_factor(data, factor)
    data.each do |category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |device_name, device_branches|
        device_branches.each do |direction, item|
          if item["price"] && item["price"] > 0
            item["price"] = (item["price"] * factor).to_i
          end
        end
      end
    end
  end
end
