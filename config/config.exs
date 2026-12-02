import Config

# secant-service is compiled here only for its modules; its own config is not
# loaded. Silence what that config would have satisfied.
config :ash, :validate_domain_config_inclusion?, false

config :phoenix, :json_library, Jason
