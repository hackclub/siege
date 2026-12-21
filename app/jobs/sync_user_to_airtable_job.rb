class SyncUserToAirtableJob < ApplicationJob
  queue_as :default

  BASE_ID = "appsTAwyYsRzZ0mCo"
  TABLE_ID = "tblPGFASW87UmyWfM"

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
    fancy_expansion_cards: "fld9syDH1J32RyCJs",
    express_fulfillment_amount: "fldIFyDRlqB2cKNkm",
    week_15_shipped_5_hours: "fldJjuURvJcpuGSpT"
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

  MAIN_DEVICE_MAPPING = {
    "framework_12" => "Framework 12",
    "framework_13" => "Framework Mainboard",
    "ipad_mini" => "iPad Mini",
    "oneplus_pad_2" => "OnePlus Pad 2",
    "galaxy_tab_s10_fe" => "Galaxy Tab S10 FE+",
    "laptop_grant_base" => "Laptop Grant"
  }

  # 31 countries Framework ships to (normalized keys)
  FRAMEWORK_SHIPPING_COUNTRIES = Set.new(%w[
    US CA GB DE FR IE NL AT AU IT ES BE TW PL DK SE FI GR EE LV LT LU MT CY SI HR PT SK HU BG RO CZ
  ]).freeze

  # Map country names/codes to normalized code
  COUNTRY_CODE_MAP = {
    "united states" => "US", "usa" => "US", "us" => "US", "united states of america" => "US",
    "canada" => "CA", "ca" => "CA",
    "united kingdom" => "GB", "uk" => "GB", "gb" => "GB", "great britain" => "GB", "england" => "GB",
    "germany" => "DE", "de" => "DE", "deutschland" => "DE",
    "france" => "FR", "fr" => "FR",
    "ireland" => "IE", "ie" => "IE",
    "netherlands" => "NL", "nl" => "NL", "the netherlands" => "NL", "holland" => "NL",
    "austria" => "AT", "at" => "AT",
    "australia" => "AU", "au" => "AU",
    "italy" => "IT", "it" => "IT", "italia" => "IT",
    "spain" => "ES", "es" => "ES", "españa" => "ES",
    "belgium" => "BE", "be" => "BE",
    "taiwan" => "TW", "tw" => "TW",
    "poland" => "PL", "pl" => "PL", "polska" => "PL",
    "denmark" => "DK", "dk" => "DK",
    "sweden" => "SE", "se" => "SE", "sverige" => "SE",
    "finland" => "FI", "fi" => "FI", "suomi" => "FI",
    "greece" => "GR", "gr" => "GR",
    "estonia" => "EE", "ee" => "EE",
    "latvia" => "LV", "lv" => "LV",
    "lithuania" => "LT", "lt" => "LT",
    "luxembourg" => "LU", "lu" => "LU",
    "malta" => "MT", "mt" => "MT",
    "cyprus" => "CY", "cy" => "CY",
    "slovenia" => "SI", "si" => "SI",
    "croatia" => "HR", "hr" => "HR", "hrvatska" => "HR",
    "portugal" => "PT", "pt" => "PT",
    "slovakia" => "SK", "sk" => "SK",
    "hungary" => "HU", "hu" => "HU", "magyarország" => "HU",
    "bulgaria" => "BG", "bg" => "BG",
    "romania" => "RO", "ro" => "RO",
    "czech republic" => "CZ", "cz" => "CZ", "czechia" => "CZ"
  }.freeze

  # US state sales tax rates (2025 estimates)
  # Combined state + average local sales tax rates (Tax Foundation, July 2025)
  # https://taxfoundation.org/data/all/state/sales-tax-rates/
  US_STATE_TAX_RATES = {
    "AL" => 0.0944, "AK" => 0.0182, "AZ" => 0.0852, "AR" => 0.0948, "CA" => 0.0898,
    "CO" => 0.0786, "CT" => 0.0635, "DE" => 0.0, "FL" => 0.0702, "GA" => 0.0744,
    "HI" => 0.045, "ID" => 0.0603, "IL" => 0.0892, "IN" => 0.07, "IA" => 0.0694,
    "KS" => 0.0878, "KY" => 0.06, "LA" => 0.1011, "ME" => 0.055, "MD" => 0.06,
    "MA" => 0.0625, "MI" => 0.06, "MN" => 0.0813, "MS" => 0.0706, "MO" => 0.0841,
    "MT" => 0.0, "NE" => 0.0697, "NV" => 0.0824, "NH" => 0.0, "NJ" => 0.066,
    "NM" => 0.0763, "NY" => 0.0853, "NC" => 0.07, "ND" => 0.0705, "OH" => 0.0723,
    "OK" => 0.0901, "OR" => 0.0, "PA" => 0.0634, "RI" => 0.07, "SC" => 0.0749,
    "SD" => 0.0611, "TN" => 0.0961, "TX" => 0.082, "UT" => 0.0742, "VT" => 0.0639,
    "VA" => 0.0577, "WA" => 0.0947, "WV" => 0.0658, "WI" => 0.0572, "WY" => 0.0556,
    "DC" => 0.06
  }.freeze

  # Canadian province/territory tax rates (GST + PST/HST combined)
  # https://www.taxtips.ca/salestaxes/sales-tax-rates-2025.htm
  CANADA_PROVINCE_TAX_RATES = {
    "AB" => 0.05,   # Alberta: GST only
    "BC" => 0.12,   # British Columbia: GST 5% + PST 7%
    "MB" => 0.12,   # Manitoba: GST 5% + RST 7%
    "NB" => 0.15,   # New Brunswick: HST 15%
    "NL" => 0.15,   # Newfoundland: HST 15%
    "NS" => 0.14,   # Nova Scotia: HST 14% (reduced from 15% on April 1, 2025)
    "NT" => 0.05,   # Northwest Territories: GST only
    "NU" => 0.05,   # Nunavut: GST only
    "ON" => 0.13,   # Ontario: HST 13%
    "PE" => 0.15,   # Prince Edward Island: HST 15%
    "QC" => 0.14975, # Quebec: GST 5% + QST 9.975%
    "SK" => 0.11,   # Saskatchewan: GST 5% + PST 6%
    "YT" => 0.05    # Yukon: GST only
  }.freeze

  # Canadian province name mapping
  CANADA_PROVINCE_MAP = {
    "alberta" => "AB", "ab" => "AB",
    "british columbia" => "BC", "bc" => "BC",
    "manitoba" => "MB", "mb" => "MB",
    "new brunswick" => "NB", "nb" => "NB",
    "newfoundland" => "NL", "newfoundland and labrador" => "NL", "nl" => "NL",
    "nova scotia" => "NS", "ns" => "NS",
    "northwest territories" => "NT", "nt" => "NT",
    "nunavut" => "NU", "nu" => "NU",
    "ontario" => "ON", "on" => "ON",
    "prince edward island" => "PE", "pei" => "PE", "pe" => "PE",
    "quebec" => "QC", "qc" => "QC", "québec" => "QC",
    "saskatchewan" => "SK", "sk" => "SK",
    "yukon" => "YT", "yt" => "YT"
  }.freeze

  # US state name mapping
  US_STATE_MAP = {
    "alabama" => "AL", "al" => "AL",
    "alaska" => "AK", "ak" => "AK",
    "arizona" => "AZ", "az" => "AZ",
    "arkansas" => "AR", "ar" => "AR",
    "california" => "CA", "ca" => "CA",
    "colorado" => "CO", "co" => "CO",
    "connecticut" => "CT", "ct" => "CT",
    "delaware" => "DE", "de" => "DE",
    "florida" => "FL", "fl" => "FL",
    "georgia" => "GA", "ga" => "GA",
    "hawaii" => "HI", "hi" => "HI",
    "idaho" => "ID", "id" => "ID",
    "illinois" => "IL", "il" => "IL",
    "indiana" => "IN", "in" => "IN",
    "iowa" => "IA", "ia" => "IA",
    "kansas" => "KS", "ks" => "KS",
    "kentucky" => "KY", "ky" => "KY",
    "louisiana" => "LA", "la" => "LA",
    "maine" => "ME", "me" => "ME",
    "maryland" => "MD", "md" => "MD",
    "massachusetts" => "MA", "ma" => "MA",
    "michigan" => "MI", "mi" => "MI",
    "minnesota" => "MN", "mn" => "MN",
    "mississippi" => "MS", "ms" => "MS",
    "missouri" => "MO", "mo" => "MO",
    "montana" => "MT", "mt" => "MT",
    "nebraska" => "NE", "ne" => "NE",
    "nevada" => "NV", "nv" => "NV",
    "new hampshire" => "NH", "nh" => "NH",
    "new jersey" => "NJ", "nj" => "NJ",
    "new mexico" => "NM", "nm" => "NM",
    "new york" => "NY", "ny" => "NY",
    "north carolina" => "NC", "nc" => "NC",
    "north dakota" => "ND", "nd" => "ND",
    "ohio" => "OH", "oh" => "OH",
    "oklahoma" => "OK", "ok" => "OK",
    "oregon" => "OR", "or" => "OR",
    "pennsylvania" => "PA", "pa" => "PA",
    "rhode island" => "RI", "ri" => "RI",
    "south carolina" => "SC", "sc" => "SC",
    "south dakota" => "SD", "sd" => "SD",
    "tennessee" => "TN", "tn" => "TN",
    "texas" => "TX", "tx" => "TX",
    "utah" => "UT", "ut" => "UT",
    "vermont" => "VT", "vt" => "VT",
    "virginia" => "VA", "va" => "VA",
    "washington" => "WA", "wa" => "WA",
    "west virginia" => "WV", "wv" => "WV",
    "wisconsin" => "WI", "wi" => "WI",
    "wyoming" => "WY", "wy" => "WY",
    "district of columbia" => "DC", "dc" => "DC", "washington dc" => "DC", "washington d.c." => "DC"
  }.freeze

  # Currency regions based on Framework's regional pricing
  CURRENCY_REGIONS = {
    "USD" => %w[US],
    "CAD" => %w[CA],
    "GBP" => %w[GB],
    "AUD" => %w[AU],
    "EUR" => %w[DE FR IE NL AT IT ES BE FI GR EE LV LT LU MT CY SI HR PT SK BG],
    "TWD" => %w[TW],
    "PLN" => %w[PL],
    "DKK" => %w[DK],
    "SEK" => %w[SE],
    "CZK" => %w[CZ],
    "HUF" => %w[HU],
    "RON" => %w[RO]
  }.freeze

  # Fallback exchange rates to USD (used if API fails)
  # Based on actual exchange rates as of January 2026 (1 local currency = X USD)
  FALLBACK_EXCHANGE_RATES = {
    "USD" => 1.0,
    "CAD" => 0.728,   # 1/1.373548
    "GBP" => 1.345,   # 1/0.743466
    "AUD" => 0.669,   # 1/1.495813
    "EUR" => 1.171,   # 1/0.853604
    "TWD" => 0.0318,  # 1/31.4405
    "PLN" => 0.278,   # 1/3.592177
    "DKK" => 0.157,   # 1/6.368112
    "SEK" => 0.108,   # 1/9.223412
    "CZK" => 0.0485,  # 1/20.611614
    "HUF" => 0.00305, # 1/327.546085
    "RON" => 0.230    # 1/4.341841
  }.freeze

  # Exchange rate API configuration
  # Using Open ExchangeRate-API (https://www.exchangerate-api.com/docs/free)
  EXCHANGE_RATE_API_URL = "https://open.er-api.com/v6/latest/USD".freeze
  EXCHANGE_RATE_CACHE_KEY = "express_fulfillment_exchange_rates".freeze
  EXCHANGE_RATE_CACHE_DURATION = 24.hours

  # Regional pricing for main device upgrades ONLY (in local currency)
  # These are the only items that use regional pricing - converted to USD
  # Based on actual Framework website pricing as of 2025
  REGIONAL_DEVICE_PRICING = {
    "USD" => {
      base_laptop_i3: 549,        # Framework 12 base (i3-1315U)
      cpu_upgrade_i5: 150,        # cpu_12: i3 -> i5-1334U ($699 - $549)
      framework_13: 70,           # framework_13_upgrade: FW13 AMD 7640U ($769) - FW12 i5 ($699)
      cpu_upgrade_ultra5: 30,     # cpu2: FW13 Intel Ultra 5 125H ($799) - FW13 AMD 7640U ($769)
      cpu_upgrade_ryzen_ai5: 100, # cpu3: FW13 AMD Ryzen AI 5 340 ($899) - FW13 Intel Ultra 5 ($799)
      stylus: 59,                 # Framework Stylus ($59)
      display_28k: 130            # 2.8K Display upgrade ($899 - $769 from FW13 7040 config)
    },
    "EUR" => {
      base_laptop_i3: 569,
      cpu_upgrade_i5: 170,        # €739 - €569 (FW12 i5 vs FW12 i3)
      framework_13: 170,          # €909 - €739 (FW13 AMD 7640U vs FW12 i5)
      cpu_upgrade_ultra5: 30,     # €939 - €909 (FW13 Intel Ultra 5 125H vs FW13 AMD 7640U)
      cpu_upgrade_ryzen_ai5: 120, # €1,059 - €939 (FW13 AMD Ryzen AI 5 340 vs FW13 Intel Ultra 5)
      stylus: 65,                 # Estimated from USD price
      display_28k: 140            # €1,049 - €909 from FW13 AMD 7040 configurator
    },
    "GBP" => {
      base_laptop_i3: 499,
      cpu_upgrade_i5: 150,        # £649 - £499 (FW12 i5 vs FW12 i3)
      framework_13: 120,          # £769 - £649 (FW13 AMD 7640U vs FW12 i5)
      cpu_upgrade_ultra5: 30,     # £799 - £769 (FW13 Intel Ultra 5 125H vs FW13 AMD 7640U)
      cpu_upgrade_ryzen_ai5: 100, # £899 - £799 (FW13 AMD Ryzen AI 5 340 vs FW13 Intel Ultra 5)
      stylus: 55,                 # Estimated from USD price
      display_28k: 130            # £899 - £769 from FW13 AMD 7040 configurator
    },
    "CAD" => {
      base_laptop_i3: 719,
      cpu_upgrade_i5: 220,        # $939 - $719 (FW12 i5 vs FW12 i3)
      framework_13: 150,          # $1,089 - $939 (FW13 AMD 7640U vs FW12 i5)
      cpu_upgrade_ultra5: 70,     # $1,159 - $1,089 (FW13 Intel Ultra 5 125H vs FW13 AMD 7640U)
      cpu_upgrade_ryzen_ai5: 130, # $1,289 - $1,159 (FW13 AMD Ryzen AI 5 340 vs FW13 Intel Ultra 5)
      stylus: 79,                 # Estimated from USD price
      display_28k: 180            # $1,269 - $1,089 from FW13 AMD 7040 configurator
    },
    "AUD" => {
      base_laptop_i3: 909,
      cpu_upgrade_i5: 280,        # $1,189 - $909 (FW12 i5 vs FW12 i3)
      framework_13: 120,          # $1,309 - $1,189 (FW13 AMD 7640U vs FW12 i5)
      cpu_upgrade_ultra5: 130,    # $1,439 - $1,309 (FW13 Intel Ultra 5 125H vs FW13 AMD 7640U)
      cpu_upgrade_ryzen_ai5: 140, # $1,579 - $1,439 (FW13 AMD Ryzen AI 5 340 vs FW13 Intel Ultra 5)
      stylus: 99,                 # Estimated from USD price
      display_28k: 260            # $1,569 - $1,309 from FW13 AMD 7040 configurator
    },
    "TWD" => {
      base_laptop_i3: 16800,      # From Framework Taiwan website
      cpu_upgrade_i5: 5200,       # $22,000 - $16,800 (FW12 i5 vs FW12 i3)
      framework_13: 3200,         # $25,200 - $22,000 (FW13 AMD 7640U vs FW12 i5)
      cpu_upgrade_ultra5: 1800,   # $27,000 - $25,200 (FW13 Intel Ultra 5 125H vs FW13 AMD 7640U)
      cpu_upgrade_ryzen_ai5: 3200, # $30,200 - $27,000 (FW13 AMD Ryzen AI 5 340 vs FW13 Intel Ultra 5)
      stylus: 1920,               # From Framework Taiwan website
      display_28k: 4500           # $29,700 - $25,200 from FW13 AMD 7040 configurator
    },
    "PLN" => {
      base_laptop_i3: 2479,         # From Framework Poland website
      cpu_upgrade_i5: 750,          # zł3,229 - zł2,479
      framework_13: 830,            # zł4,059 - zł3,229 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 160,      # zł4,219 - zł4,059 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 550,   # zł4,769 - zł4,219 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 290,                  # From Framework Poland website
      display_28k: 630              # From Framework Poland configurator
    },
    "DKK" => {
      base_laptop_i3: 4519,         # From Framework Denmark website
      cpu_upgrade_i5: 1350,         # kr5,869 - kr4,519
      framework_13: 1090,           # kr6,959 - kr5,869 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 360,      # kr7,319 - kr6,959 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 840,   # kr8,159 - kr7,319 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 509,                  # From Framework Denmark website
      display_28k: 1120             # kr8,079 - kr6,959 from FW13 AMD 7040 configurator
    },
    "SEK" => {
      base_laptop_i3: 6829,         # From Framework Sweden website
      cpu_upgrade_i5: 2040,         # kr8,869 - kr6,829
      framework_13: 1790,           # kr10,659 - kr8,869 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 480,      # kr11,139 - kr10,659 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 1360,  # kr12,499 - kr11,139 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 775,                  # From Framework Sweden website
      display_28k: 1720             # kr12,379 - kr10,659 from FW13 AMD 7040 configurator
    },
    "CZK" => {
      base_laptop_i3: 14490,        # From Framework Czech Republic website
      cpu_upgrade_i5: 4400,         # Kč18,890 - Kč14,490
      framework_13: 3900,           # Kč22,790 - Kč18,890 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 1000,     # Kč23,790 - Kč22,790 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 2600,  # Kč26,390 - Kč23,790 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 1690,                 # From Framework Czech website
      display_28k: 3600             # Kč26,390 - Kč22,790 from FW13 AMD 7040 configurator
    },
    "HUF" => {
      base_laptop_i3: 249990,       # From Framework Hungary website
      cpu_upgrade_i5: 70000,        # Ft319,990 - Ft249,990
      framework_13: 60000,          # Ft379,990 - Ft319,990 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 20000,    # Ft399,990 - Ft379,990 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 45000, # Ft444,990 - Ft399,990 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 27690,                # From Framework Hungary website
      display_28k: 60000            # Ft439,990 - Ft379,990 from FW13 AMD 7040 configurator
    },
    "RON" => {
      base_laptop_i3: 2849,         # From Framework Romania website
      cpu_upgrade_i5: 850,          # lei3,699 - lei2,849
      framework_13: 780,            # lei4,479 - lei3,699 (FW13 AMD - FW12 i5)
      cpu_upgrade_ultra5: 190,      # lei4,669 - lei4,479 (FW13 Ultra 5 - FW13 AMD)
      cpu_upgrade_ryzen_ai5: 580,   # lei5,249 - lei4,669 (FW13 AI 5 - FW13 Ultra 5)
      stylus: 325,                  # From Framework Romania website
      display_28k: 710              # lei5,189 - lei4,479 from FW13 AMD 7040 configurator
    }
  }.freeze

  # Static USD pricing for all other components (from original plan)
  # These do NOT use regional pricing - always in USD
  STATIC_USD_PRICING = {
    ssd_500gb: 100,              # Base SSD cost
    ssd_500gb_fw13: 82,          # SSD cost if has FW13 upgrade (discounted)
    ssd_1tb: 135,                # 1TB upgrade (no FW13 discount)
    ssd_2tb: 270,                # 2TB upgrade
    ssd_2tb_fw13: 230,           # 2TB upgrade if has FW13 upgrade
    base_ram_8gb: 80,            # Base 8GB RAM (not included in base laptop)
    ram_8gb: 80,                 # Per 8GB RAM upgrade purchase
    charger: 35,                 # Charger (always included)
    normal_card: 11,             # Per normal expansion card
    fancy_card: 25,              # Per fancy expansion card
    fancy_customization: 10,     # Per fancy customization option
    storage_card_250gb: 45,      # 250GB storage expansion card
    storage_card_1tb: 125,       # 1TB storage expansion card
    extras_tax_rate: 0.10,       # 10% tax on extras for non-US/CA/UK countries
    uk_tax_rate: 0.15,           # 15% tax on extras for UK
    static_extra: 15             # Static $15 extra added to final total
  }.freeze

  def perform(user_id)
    user = User.find_by(id: user_id)
    unless user
      Rails.logger.warn "[SyncUserToAirtableJob] User #{user_id} not found"
      return
    end

    unless ENV["UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"].present?
      Rails.logger.error "[SyncUserToAirtableJob] Missing UNIFIED_DB_INTEGRATION_AIRTABLE_KEY"
      return
    end

    Rails.logger.info "[SyncUserToAirtableJob] Syncing user #{user.id} (#{user.slack_id})"

    fields = build_fields_for_user(user)
    slack_id_value = fields[FIELD_IDS[:slack_id]]

    if slack_id_value.blank?
      Rails.logger.warn "[SyncUserToAirtableJob] User #{user.id} has no slack_id"
      return
    end

    # Find existing record by Slack ID
    existing_record = find_existing_record(slack_id_value)

    if existing_record
      # Update existing record
      fields.each { |k, v| existing_record[k] = v }
      with_rate_limit_retry(operation: "update") { table.batch_update([ existing_record ]) }
      Rails.logger.info "[SyncUserToAirtableJob] Updated user #{user.id} in Airtable"
    else
      # Create new record
      record = table.new(fields)
      with_rate_limit_retry(operation: "create") { table.batch_create([ record ]) }
      Rails.logger.info "[SyncUserToAirtableJob] Created user #{user.id} in Airtable"
    end
  rescue => e
    Rails.logger.error "[SyncUserToAirtableJob] Failed to sync user #{user_id}: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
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

  def find_existing_record(slack_id)
    records = with_rate_limit_retry(operation: "find") do
      table.all(filter: "{Slack ID} = '#{slack_id}'")
    end
    records.first
  end

  def build_fields_for_user(user, include_weekly_goals: false)
    helpers = ApplicationController.helpers
    address = user.address

    fields = {}
    fields[FIELD_IDS[:slack_id]] = user.slack_id
    fields[FIELD_IDS[:slack_display_name]] = user.display_name.presence || user.name
    fields[FIELD_IDS[:email]] = user.email&.downcase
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
        shipped = user.projects
          .where(created_at: week_start_date.beginning_of_day..week_end_date.end_of_day)
          .where(status: [ "submitted", "pending_voting", "waiting_on_review", "finished" ])
          .exists?
      end
      fields[WEEK_SHIPPED_FIELD_IDS[week_num]] = shipped
    end

    # Weekly goals (only included in batch syncs)
    if include_weekly_goals
      (1..14).each do |week_num|
        user_week = user.user_weeks.find_by(week: week_num)
        goal = if user_week
          user_week.effective_hour_goal.to_f
        else
          week_num == 5 ? 9.0 : 10.0
        end
        fields[WEEK_GOAL_FIELD_IDS[week_num]] = goal.round(1)
      end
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

    # Express fulfillment amount (Framework 12 users only)
    express_amount = express_fulfillment_amount_for_user(user)
    fields[FIELD_IDS[:express_fulfillment_amount]] = express_amount if express_amount

    # Week 15 shipped with 5+ hours
    fields[FIELD_IDS[:week_15_shipped_5_hours]] = week_15_shipped_with_5_hours?(user, helpers)

    fields
  end

  def week_15_shipped_with_5_hours?(user, helpers)
    range = helpers.week_date_range(15)
    return false unless range

    week_start_date = Date.parse(range[0])
    week_end_date = Date.parse(range[1])
    submitted_statuses = %w[submitted pending_voting waiting_on_review finished]

    week_15_projects = user.projects
      .where(created_at: week_start_date.beginning_of_day..week_end_date.end_of_day)
      .where(status: submitted_statuses)

    week_15_projects.any? do |project|
      seconds = helpers.user_hackatime_time_for_projects(user, Project.where(id: project.id), range)
      hours = seconds / 3600.0
      hours >= 5.0
    end
  end

  def main_device_for_user(user)
    return nil if user.main_device.blank?

    if user.main_device == "framework_12"
      # Check by ID and title for legacy compatibility
      has_fw16 = user_has_purchase?(user, "framework_16_upgrade_12")
      has_fw13 = user_has_purchase?(user, "framework_13_upgrade")
      Rails.logger.info "[SyncUserToAirtableJob] User #{user.id} main_device check: main_device=#{user.main_device}, has_fw16=#{has_fw16}, has_fw13=#{has_fw13}"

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
      Rails.logger.warn "[SyncUserToAirtableJob] tech_tree_data.json not found or empty"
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
      Rails.logger.warn "[SyncUserToAirtableJob] No tech tree items found in config"
      return nil
    end

    # Get all user's shop purchases for debugging
    all_purchases = user.shop_purchases.pluck(:item_name)

    # Count purchases by item_name
    purchase_counts = user.shop_purchases
      .where(item_name: all_searchable_names)
      .group(:item_name)
      .count

    # Log purchases that don't match any tech tree item (might indicate data issues)
    unmatched = all_purchases.uniq - all_searchable_names
    tech_tree_like_unmatched = unmatched.select { |name| name.match?(/framework|ram|cpu|ssd|upgrade|expansion|grant/i) }
    if tech_tree_like_unmatched.any?
      Rails.logger.warn "[SyncUserToAirtableJob] User #{user.id} has tech-tree-like purchases not matching config: #{tech_tree_like_unmatched.inspect}"
    end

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

    Rails.logger.info "[SyncUserToAirtableJob] User #{user.id} upgrades: #{upgrade_strings.inspect}"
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
    search_names = [ item_id, title ].compact
    result = user.shop_purchases.exists?(item_name: search_names)
    Rails.logger.debug "[SyncUserToAirtableJob] user_has_purchase? user=#{user.id}, item_id=#{item_id}, title=#{title}, search_names=#{search_names.inspect}, result=#{result}"
    result
  end

  # Check if user has any of the given item IDs (avoids double-counting when IDs share the same title)
  def user_has_purchase_any?(user, item_ids)
    lookups = tech_tree_lookups
    # Collect all unique IDs and their corresponding titles
    search_names = item_ids.dup
    item_ids.each do |item_id|
      title = lookups[:id_to_title][item_id]
      search_names << title if title.present?
    end
    user.shop_purchases.exists?(item_name: search_names.uniq)
  end

  # Count purchases for an item by ID (falls back to title for legacy)
  def user_purchase_count(user, item_id)
    count = user.shop_purchases.where(item_name: item_id).count
    return count if count > 0

    lookups = tech_tree_lookups
    title = lookups[:id_to_title][item_id]
    return 0 if title.blank?

    user.shop_purchases.where(item_name: title).count
  end

  # Count purchases for multiple item IDs that share the same title (e.g., ram_12/ram_13 both have "+8GB RAM")
  # Handles mixed storage: some by ID, some by title - counts all unique matches
  def user_purchase_count_for_items(user, item_ids, shared_title)
    all_names = item_ids + [ shared_title ]
    user.shop_purchases.where(item_name: all_names).count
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
    physical_item_names = PhysicalItem.where(digital: false).pluck(:name)

    # Get unfulfilled physical items from PhysicalItem table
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

    readable_items = items.map { |item| item_to_human_readable(item) }
    readable_items.join(", ")
  end

  def unfulfilled_digital_items_for_user(user)
    digital_item_names = PhysicalItem.where(digital: true).pluck(:name)

    items = user.shop_purchases
      .where(fulfilled: false)
      .where(item_name: digital_item_names)
      .where.not(item_name: "Time travelling mercenary")
      .pluck(:item_name)

    return nil if items.empty?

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
    # Use user_purchase_count_for_items to avoid double-counting when stored by title
    usb_expansion_cards = user_purchase_count_for_items(
      user, [ "expansion_card_12", "expansion_card_13" ], "USB Expansion Card"
    )

    # Count fancy expansion cards purchased (framework_12 and framework_13 mainboard branches)
    fancy_expansion_cards = user_purchase_count_for_items(
      user, [ "fancy_expansion_card_12", "fancy_expansion_card_13" ], "Fancy Expansion Card"
    )

    # Normal = 4 (base) + USB bought - fancy bought
    normal_count = 4 + usb_expansion_cards - fancy_expansion_cards
    normal_count = [ normal_count, 0 ].max

    {
      normal: normal_count,
      fancy: fancy_expansion_cards
    }
  end

  def express_fulfillment_amount_for_user(user)
    return nil unless user.main_device == "framework_12"

    address = user.address
    return nil if address.nil?

    country_name = address.human_country || address.country
    return nil if country_name.blank?

    country_code = normalize_country(country_name)
    unless country_code && FRAMEWORK_SHIPPING_COUNTRIES.include?(country_code)
      Rails.logger.warn "[SyncUserToAirtableJob] User #{user.id}: country '#{country_name}' not in Framework shipping countries"
      return nil
    end

    # Get currency and regional device pricing for this country
    currency = currency_for_country(country_code)
    device_pricing = REGIONAL_DEVICE_PRICING[currency]

    unless device_pricing
      Rails.logger.warn "[SyncUserToAirtableJob] User #{user.id}: no pricing data for currency '#{currency}'"
      return nil
    end

    # Get live exchange rate (cached for 24 hours, falls back to static rates if API fails)
    exchange_rate = get_exchange_rate(currency)

    has_fw13_upgrade = user_has_purchase?(user, "framework_13_upgrade")

    # === REGIONAL PRICING (converted to USD) ===
    # Base laptop cost (i3) - regional, convert to USD
    base_cost_usd = device_pricing[:base_laptop_i3] * exchange_rate

    # CPU and device upgrades - regional, convert to USD
    device_upgrades_usd = device_upgrade_cost_for_user(user, device_pricing, exchange_rate)

    # === STATIC USD PRICING ===
    # SSD cost based on tier (static USD, with FW13 discount)
    ssd_cost_usd = ssd_cost_for_user(user, has_fw13_upgrade)

    # RAM cost (static USD: $80 for base 8GB + $80 per upgrade)
    # Count by ID first, then fall back to title for legacy (avoiding double-count)
    ram_count = user_purchase_count_for_items(user, [ "ram_12", "ram_13" ], "+8GB RAM")
    # US users get free RAM (base + upgrades) for 16GB (1 upgrade) or 32GB (3 upgrades)
    if country_code == "US" && (ram_count == 1 || ram_count == 3)
      base_ram_cost_usd = 0
      ram_upgrade_cost_usd = 0
    else
      base_ram_cost_usd = STATIC_USD_PRICING[:base_ram_8gb]
      ram_upgrade_cost_usd = ram_count * STATIC_USD_PRICING[:ram_8gb]
    end

    # Charger always included (static USD: $35)
    charger_cost_usd = STATIC_USD_PRICING[:charger]

    # Expansion cards (static USD: normal $10 each, fancy $20 each)
    expansion_counts = expansion_cards_for_user(user)
    normal_cards_cost_usd = expansion_counts[:normal] * STATIC_USD_PRICING[:normal_card]
    fancy_cards_cost_usd = expansion_counts[:fancy] * STATIC_USD_PRICING[:fancy_card]

    # Fancy customization options (static USD: $10 each)
    fancy_customization_count = user_purchase_count(user, "fancy_customization_option")
    fancy_customization_cost_usd = fancy_customization_count * STATIC_USD_PRICING[:fancy_customization]

    # Storage expansion cards (static USD)
    storage_card_250gb_count = user_purchase_count_for_items(
      user, [ "storage_expansion_card_12", "storage_expansion_card_13" ], "250GB Storage Expansion Card"
    )
    storage_card_1tb_count = user_purchase_count_for_items(
      user, [ "big_storage_expansion_card_12", "big_storage_expansion_card_13" ], "1TB Storage Expansion Card"
    )
    storage_cards_cost_usd = (storage_card_250gb_count * STATIC_USD_PRICING[:storage_card_250gb]) +
                             (storage_card_1tb_count * STATIC_USD_PRICING[:storage_card_1tb])

    # Calculate subtotal in USD (pre-tax)
    subtotal_usd = base_cost_usd + device_upgrades_usd + ssd_cost_usd +
                   base_ram_cost_usd + ram_upgrade_cost_usd +
                   charger_cost_usd + normal_cards_cost_usd + fancy_cards_cost_usd +
                   fancy_customization_cost_usd + storage_cards_cost_usd

    # Apply tax based on country (on USD subtotal)
    total_usd = apply_tax_usd(subtotal_usd, base_cost_usd, country_code, address.state)

    # Add static $15 extra
    total_usd += STATIC_USD_PRICING[:static_extra]

    total_usd.round(2)
  end

  def currency_for_country(country_code)
    CURRENCY_REGIONS.each do |currency, countries|
      return currency if countries.include?(country_code)
    end
    "USD" # Default fallback
  end

  def get_exchange_rate(currency)
    return 1.0 if currency == "USD"

    rates = fetch_exchange_rates
    return FALLBACK_EXCHANGE_RATES[currency] || 1.0 unless rates

    # API returns rates FROM USD, we need rate TO USD (inverse)
    # e.g., if 1 USD = 1.35 CAD, then 1 CAD = 1/1.35 = 0.74 USD
    rate_from_usd = rates[currency]
    if rate_from_usd && rate_from_usd > 0
      (1.0 / rate_from_usd).round(6)
    else
      FALLBACK_EXCHANGE_RATES[currency] || 1.0
    end
  end

  def fetch_exchange_rates
    Rails.cache.fetch(EXCHANGE_RATE_CACHE_KEY, expires_in: EXCHANGE_RATE_CACHE_DURATION) do
      fetch_exchange_rates_from_api
    end
  rescue => e
    Rails.logger.warn "[SyncUserToAirtableJob] Cache error fetching exchange rates: #{e.message}"
    fetch_exchange_rates_from_api
  end

  def fetch_exchange_rates_from_api
    require "net/http"
    require "json"

    uri = URI(EXCHANGE_RATE_API_URL)
    response = Net::HTTP.get_response(uri)

    if response.is_a?(Net::HTTPSuccess)
      data = JSON.parse(response.body)
      rates = data["rates"]
      Rails.logger.info "[SyncUserToAirtableJob] Fetched live exchange rates from API"
      rates
    else
      Rails.logger.warn "[SyncUserToAirtableJob] Exchange rate API returned #{response.code}, using fallback rates"
      nil
    end
  rescue => e
    Rails.logger.warn "[SyncUserToAirtableJob] Failed to fetch exchange rates: #{e.message}, using fallback rates"
    nil
  end

  def device_upgrade_cost_for_user(user, device_pricing, exchange_rate)
    cost_local = 0

    # CPU Upgrade (i3 -> i5 for FW12, or base -> Ultra 7 for FW13)
    # Check both FW12 and FW13 IDs since item_name depends on user's main_device
    if user_has_purchase_any?(user, [ "cpu_12", "cpu_13" ])
      cost_local += device_pricing[:cpu_upgrade_i5]
    end

    # framework_13_upgrade: FW12 -> FW13 mainboard
    if user_has_purchase?(user, "framework_13_upgrade")
      cost_local += device_pricing[:framework_13]
    end

    # CPU Upgrade 2: Ultra 5 125H (FW12) or Ryzen AI 7 350 (FW13)
    if user_has_purchase_any?(user, [ "cpu2_12", "cpu2_13" ])
      cost_local += device_pricing[:cpu_upgrade_ultra5]
    end

    # CPU Upgrade 3: Ryzen AI 5 340 (FW12) or Ultra 7 165H (FW13)
    if user_has_purchase_any?(user, [ "cpu3_12", "cpu3_13" ])
      cost_local += device_pricing[:cpu_upgrade_ryzen_ai5]
    end

    # Framework Stylus (only exists in FW12 branch)
    if user_has_purchase?(user, "stylus_12")
      cost_local += device_pricing[:stylus]
    end

    # 2.8K Display upgrade (only exists in FW12 branch)
    if user_has_purchase?(user, "display_2k8_12")
      cost_local += device_pricing[:display_28k]
    end

    # Convert to USD
    cost_local * exchange_rate
  end

  def ssd_cost_for_user(user, has_fw13_upgrade)
    ssd_tier = user_ssd_tier(user)

    case ssd_tier
    when :ssd_2tb
      has_fw13_upgrade ? STATIC_USD_PRICING[:ssd_2tb_fw13] : STATIC_USD_PRICING[:ssd_2tb]
    when :ssd_1tb
      STATIC_USD_PRICING[:ssd_1tb]
    else
      has_fw13_upgrade ? STATIC_USD_PRICING[:ssd_500gb_fw13] : STATIC_USD_PRICING[:ssd_500gb]
    end
  end

  def user_ssd_tier(user)
    # Use user_has_purchase_any? to avoid double-counting when stored by title
    if user_has_purchase_any?(user, [ "ssd_2tb_12", "ssd_2tb_13" ])
      :ssd_2tb
    elsif user_has_purchase_any?(user, [ "ssd_12", "ssd_13" ])
      :ssd_1tb
    else
      :ssd_500gb
    end
  end

  def normalize_country(country_name)
    return nil if country_name.blank?
    normalized = country_name.to_s.strip.downcase
    COUNTRY_CODE_MAP[normalized] || (FRAMEWORK_SHIPPING_COUNTRIES.include?(country_name.upcase) ? country_name.upcase : nil)
  end

  def normalize_us_state(state_name)
    return nil if state_name.blank?
    normalized = state_name.to_s.strip.downcase
    US_STATE_MAP[normalized] || (US_STATE_TAX_RATES.key?(state_name.upcase) ? state_name.upcase : nil)
  end

  def normalize_ca_province(province_name)
    return nil if province_name.blank?
    normalized = province_name.to_s.strip.downcase
    CANADA_PROVINCE_MAP[normalized] || (CANADA_PROVINCE_TAX_RATES.key?(province_name.upcase) ? province_name.upcase : nil)
  end

  def apply_tax_usd(subtotal_usd, base_cost_usd, country_code, state_or_province)
    extras_usd = subtotal_usd - base_cost_usd

    case country_code
    when "US"
      state_code = normalize_us_state(state_or_province)
      tax_rate = US_STATE_TAX_RATES[state_code] || 0.0
      if state_code.nil? && state_or_province.present?
        Rails.logger.warn "[SyncUserToAirtableJob] Unknown US state '#{state_or_province}', using 0% tax"
      end
      subtotal_usd * (1 + tax_rate)
    when "CA"
      province_code = normalize_ca_province(state_or_province)
      tax_rate = CANADA_PROVINCE_TAX_RATES[province_code] || 0.05
      if province_code.nil? && state_or_province.present?
        Rails.logger.warn "[SyncUserToAirtableJob] Unknown CA province '#{state_or_province}', using 5% GST"
      end
      subtotal_usd * (1 + tax_rate)
    when "GB"
      # UK: base device is tax-free, +15% on extras only
      base_cost_usd + (extras_usd * (1 + STATIC_USD_PRICING[:uk_tax_rate]))
    else
      # Non-US/CA/UK: base device is tax-free, +10% on extras only
      base_cost_usd + (extras_usd * (1 + STATIC_USD_PRICING[:extras_tax_rate]))
    end
  end

  def with_rate_limit_retry(max_attempts: 6, base_sleep: 1.0, jitter: 0.5, operation: nil)
    attempt = 0
    begin
      attempt += 1
      yield
    rescue => e
      if rate_limit_error?(e) && attempt < max_attempts
        wait = rate_limit_wait_seconds(e)
        if wait
          Rails.logger.warn "[SyncUserToAirtableJob] 429 rate limit on #{operation || 'operation'}: sleeping #{wait}s"
          sleep wait
        else
          sleep_seconds = (base_sleep * (2 ** (attempt - 1))) + rand * jitter
          Rails.logger.warn "[SyncUserToAirtableJob] Throttled on #{operation || 'operation'}: attempt #{attempt}/#{max_attempts}, sleeping #{sleep_seconds.round(2)}s"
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
