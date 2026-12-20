ENV["RAILS_ENV"] ||= "test"
abort "Run specs only in the test environment" unless ENV["RAILS_ENV"] == "test"

require_relative "../config/environment"
require "rspec/rails"

ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods
  config.use_transactional_fixtures = true
end
