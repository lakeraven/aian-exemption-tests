# frozen_string_literal: true
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Selects and boots the engine adapter named by AIAN_ENGINE (no default: the
# suite is engine-neutral, so the engine is always named explicitly). Engines
# are discovered from adapters/<engine>/adapter.rb; see lib/aian_behavior.rb.
require_relative "../../lib/aian_behavior"
require "rspec/expectations"
World(RSpec::Matchers)

engine = ENV.fetch("AIAN_ENGINE") do
  raise "Set AIAN_ENGINE to one of: #{AianBehavior.available_engines.join(", ")}"
end
adapter_class = AianBehavior.adapter_class(engine)
adapter_class.check_contract!
AianBehavior.refuse_production_env!
adapter_class.boot!(ENV)
adapter_class.assert_safe_environment!
AIAN_ADAPTER = adapter_class.new

Before do
  # Checked again before every reset!, which deletes data.
  AianBehavior.refuse_production_env!
  AIAN_ADAPTER.class.assert_safe_environment!
  AIAN_ADAPTER.reset!
end

# Per-component tally printed at exit (feeds the README results table).
AianBehaviorResults = Hash.new { |h, k| h[k] = Hash.new(0) }

After do |scenario|
  component = scenario.location.file[%r{features/(?:\d+_)?([a-z_]+)\.feature}, 1] || "unknown"
  status =
    if scenario.failed? then :fail
    elsif scenario.status == :skipped then :not_applicable
    else :pass
    end
  AianBehaviorResults[component][:personas] += 1
  AianBehaviorResults[component][status] += 1
end

at_exit do
  next if AianBehaviorResults.empty?

  rows = AianBehaviorResults.sort.map do |component, c|
    "| #{component} | #{c[:personas]} | #{c[:pass]} | #{c[:fail]} | #{c[:not_applicable]} |"
  end
  puts
  puts "AI/AN behavior results (engine: #{AIAN_ADAPTER.name})"
  puts "| component | personas | pass | fail | not applicable |"
  puts "|---|---|---|---|---|"
  puts rows
end
