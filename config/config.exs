import Config

# secant-service is compiled here only for its modules; its own config is not
# loaded. Silence what that config would have satisfied.
config :ash, :validate_domain_config_inclusion?, false

config :phoenix, :json_library, Jason

# as in the service, so bodies that show local time behave the same
config :elixir, :time_zone_database, Tzdata.TimeZoneDatabase

# no downloads of time zone updates while testing
config :tzdata, :autoupdate, :disabled
