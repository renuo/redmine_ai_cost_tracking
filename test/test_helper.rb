# frozen_string_literal: true

require "factory_bot_rails"
FactoryBot.definition_file_paths = [File.expand_path("factories", __dir__)]
FactoryBot.find_definitions

require File.expand_path(File.dirname(__FILE__) + "/../../../test/test_helper")
