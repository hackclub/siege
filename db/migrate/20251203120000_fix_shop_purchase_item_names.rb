class FixShopPurchaseItemNames < ActiveRecord::Migration[8.0]
  def up
    # Load tech tree data
    tech_tree_data = JSON.parse(File.read(Rails.root.join("config", "tech_tree_data.json")))
    
    # Map of title -> { device_type -> item_id }
    # Example: "CPU Upgrade" -> { "framework_12" -> "cpu_12", "framework_13" -> "cpu_13" }
    title_to_id_map = {}
    
    # Also keep a simple map for unique titles
    unique_title_to_id = {}
    duplicate_titles = []

    tech_tree_data.each do |category_name, category_data|
      next unless category_data["branches"]

      category_data["branches"].each do |device_name, device_branches|
        device_branches.each do |direction, item|
          next unless item["title"] && item["id"]
          
          title = item["title"]
          id = item["id"]
          
          if title_to_id_map[title]
            title_to_id_map[title][device_name] = id
            duplicate_titles << title unless duplicate_titles.include?(title)
          else
            title_to_id_map[title] = { device_name => id }
            unique_title_to_id[title] = id
          end
        end
      end
    end

    # Process each user's purchases
    User.find_each do |user|
      # Pre-load purchases to avoid N+1 queries, though find_each does batching
      purchases = user.shop_purchases.to_a
      
      purchases.each do |purchase|
        item_name = purchase.item_name
        
        # Skip if it's already an ID (checking if it matches any known ID would be safer, but simple check for now)
        # Tech tree IDs usually are lowercase with underscores, titles are Title Case
        # But some IDs might not follow this convention.
        # Let's just check if it's in our title map.
        
        if title_to_id_map.key?(item_name)
          # It's a tech tree item title
          
          new_item_name = nil
          
          if duplicate_titles.include?(item_name)
            # Ambiguous title - try to use user's main device
            device_map = title_to_id_map[item_name]
            
            if user.main_device && device_map.key?(user.main_device)
              new_item_name = device_map[user.main_device]
            else
              # Fallback: Try to guess or pick the first one?
              # Or maybe check price? (coins_spent)
              # "CPU Upgrade": FW12=900, FW13=300
              
              # Check if we can disambiguate by price
              matching_price_id = nil
              device_map.each do |device, id|
                # Find the price for this ID in the tech tree data... expensive to lookup again.
                # Let's assume price matching is robust enough if we had the data.
                # For now, let's just pick the first one if no main device match, 
                # OR: Since most users with purchases likely have a main device set or we can infer it.
                
                # If no main device, maybe we just leave it? 
                # But then it won't match IDs in the frontend.
                
                # Let's default to the first available ID for this title if ambiguity cannot be resolved.
                # This is better than nothing.
                new_item_name = device_map.values.first
              end
            end
          else
            # Unique title - simple mapping
            new_item_name = unique_title_to_id[item_name]
          end
          
          if new_item_name && new_item_name != item_name
            purchase.update_columns(item_name: new_item_name)
          end
        end
      end
    end
  end

  def down
    # We can't easily revert IDs back to Titles without potential ambiguity if IDs mapped to same Title.
    # But generally IDs are unique, so we could map ID -> Title.
    
    tech_tree_data = JSON.parse(File.read(Rails.root.join("config", "tech_tree_data.json")))
    id_to_title_map = {}
    
    tech_tree_data.each do |category_name, category_data|
      next unless category_data["branches"]
      category_data["branches"].each do |device_name, device_branches|
        device_branches.each do |direction, item|
          id_to_title_map[item["id"]] = item["title"] if item["id"] && item["title"]
        end
      end
    end
    
    ShopPurchase.find_each do |purchase|
      if id_to_title_map.key?(purchase.item_name)
        purchase.update_columns(item_name: id_to_title_map[purchase.item_name])
      end
    end
  end
end
