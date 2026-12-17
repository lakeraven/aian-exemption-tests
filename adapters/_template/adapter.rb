# frozen_string_literal: true
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Starting point for a new engine. Copy this directory to adapters/<engine>/,
# rename the class to AianBehavior::<Engine>Adapter, and fill in each method.
# Directories whose names start with "_" are never loaded, so this file only
# serves as the example.
#
# The rule that matters: map persona facts onto the engine's own input and read
# the engine's own determination. Never decide the outcome in the adapter. For
# a fact that is true for the persona and that the engine cannot accept, run
# the engine with the facts it can accept, then raise NoEngineInput with what it
# returned, so the failure shows both the gap and the engine's answer.
module AianBehavior
  class TemplateAdapter < Adapter
    # Load the application, open connections, read settings from env.
    def self.boot!(env); end

    def name = "Example engine"

    # Until you replace this, the suite refuses to run your adapter. Prove,
    # positively, that you are connected to a throwaway test environment your
    # runner created (see the OSCER adapter's run token), and raise
    # AianBehavior::UnsafeEnvironment otherwise. Checking a name is not enough.
    # def self.assert_safe_environment!; end

    # Remove every applicant and determination the previous scenario created.
    # The suite has already called assert_safe_environment! when this runs.
    def reset!; end

    # facts and state_data use the vocabulary in lib/aian_behavior.rb
    # (PERSON_FACTS, CONTEXT_FACTS, STATE_DATA). Return any handle you like.
    def applicant(label, facts:, state_data:)
      { label: label, facts: facts, state_data: state_data }
    end

    # Run the engine's initial determination and translate it into a Result.
    def determine(handle)
      unsupported = handle[:facts].select { |fact, value| AianBehavior.truthy?(value) && !CONTEXT_FACTS.include?(fact) }.keys
      raise NoEngineInput.new(unsupported.join(", "), observed: :not_excluded) if unsupported.any?

      Result.new(outcome: :not_excluded, member_asked: false, detail: "template adapter: no engine attached")
    end

    # Run a later scheduled check (:monthly or :six_month), adding any new state data.
    def next_check(handle, _kind, state_data_update: {})
      determine(handle.merge(state_data: handle[:state_data].merge(state_data_update)))
    end
  end
end
