# frozen_string_literal: true
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Engine-neutral contract for the AI/AN community-engagement exclusion suite.
#
# The Gherkin features speak only in persona facts (what is true about the
# person under 42 CFR 447.51 / 136.12) and state-held data (what the Medicaid
# agency already has on file). Each engine gets one adapter that translates
# those facts into the engine's real input format and runs the engine's real
# determination. An adapter must NOT decide whether the person meets the 447.51 definition: if the engine
# has no input for a fact, the adapter raises NoEngineInput and the scenario
# fails with "engine has no input for <fact>".
module AianBehavior
  # Raised when a persona fact cannot be expressed in the engine's input data.
  class NoEngineInput < StandardError
    attr_reader :fact

    def initialize(fact, observed: nil)
      @fact = fact
      msg = "engine has no input for #{fact}"
      msg += " (with only the facts it can accept, the engine returned: #{observed})" if observed
      super(msg)
    end
  end

  # Raised when a component does not apply to the engine. A step that rescues it
  # skips the scenario, and the results table counts it as not applicable.
  class NotApplicable < StandardError; end

  # Outcome of one determination run.
  Result = Struct.new(:outcome, :member_asked, :detail, keyword_init: true) do
    # :excluded, :not_excluded or :pending
    def excluded? = outcome == :excluded
  end

  FALSY = %w[no none false 0 n].freeze

  # Facts that describe circumstances with no legal effect under 447.51 on
  # their own (where someone lives, for example). Adapters may drop these
  # without raising, because the expected outcome never depends on them alone.
  CONTEXT_FACTS = %w[
    lives_in_alaska
    lives_in_california
    age
  ].freeze

  # Every persona fact the features use, with the legal basis it stands for.
  # Kept here so a new adapter author can see the whole vocabulary at once.
  PERSON_FACTS = {
    "enrolled_federally_recognized_tribe" => "447.51 Indian (1): member of a federally recognized tribe",
    "urban_center_resident" => "447.51 Indian (2): resides in an urban center (25 U.S.C. 1603(13)/(28))",
    "member_state_recognized_tribe" => "447.51 Indian (2): member of a state-recognized tribe or group",
    "member_tribe_terminated_since_1940" => "447.51 Indian (2): member of a tribe terminated since 1940",
    "descendant_degree_of_tribal_member" => "447.51 Indian (2): 1st/2nd-degree descendant of a tribal member (integer degree)",
    "alaska_native_ancsa_shareholder" => "447.51 Indian (2)/(4): Eskimo, Aleut or other Alaska Native (ANCSA shareholder)",
    "alaska_native_descendant_of_ancsa_shareholder" => "447.51 Indian (2)/(4): Alaska Native by descent from an ANCSA shareholder",
    "ihs_eligible_136_12" => "447.51 lead-in: determined eligible as an Indian under 42 CFR 136.12",
    "ihs_determined_not_eligible" => "Negative IHS determination under 136.12",
    "california_indian_25_usc_1679" => "447.51 Indian (4): California Indian eligible under 25 U.S.C. 1679",
    "race_box_aian" => "Self-reported AI/AN race on the application (NOT a 447.51 prong)",
    "self_attests_meets_447_51" => "Member attests that they meet the 447.51 definition (no documents; 435.557(b)(2)(iii))",
    "documents_available" => "Whether the member has documents (CDIB, tribal ID, etc.)",
    "documents_requested" => "The agency has asked the member for documents"
  }.freeze

  STATE_DATA = {
    "aian_cost_sharing_exemption" => "Agency's existing 447.56 AI/AN cost-sharing exemption flag (active|ended)",
    "itu_claim" => "Agency holds a paid claim from an IHS, tribal or urban Indian (I/T/U) provider"
  }.freeze

  def self.truthy?(value)
    !FALSY.include?(value.to_s.strip.downcase) && !value.to_s.strip.empty?
  end

  # Base class. Subclasses implement the methods that raise NotImplementedError.
  class Adapter
    # Boot the engine under test. Called once, before any scenario, with the
    # process environment. An adapter that needs to load an application, open
    # a connection or read engine-specific settings does it here and raises
    # with a clear message when a setting is missing. The default does nothing.
    def self.boot!(_env); end

    # Engine name for reports.
    def name = raise(NotImplementedError)

    # Clear all engine state between scenarios.
    def reset! = raise(NotImplementedError)

    # Register an applicant. Returns an opaque handle.
    # @param label [String] persona name
    # @param facts [Hash{String=>String}] PERSON_FACTS / CONTEXT_FACTS
    # @param state_data [Hash{String=>String}] STATE_DATA
    def applicant(label, facts:, state_data:) = raise(NotImplementedError)

    # Run the engine's exclusion determination for the applicant's initial check.
    # @return [Result]
    def determine(handle) = raise(NotImplementedError)

    # Run a later scheduled check (:monthly or :six_month). +state_data_update+
    # is new information the agency received since the last check; an empty
    # hash means "no new information bearing on the exclusion".
    # @return [Result]
    def next_check(handle, kind, state_data_update: {}) = raise(NotImplementedError)
  end

  # Adapter registry: engines are discovered from adapters/<engine>/adapter.rb,
  # so adding an engine means adding one directory and nothing else in the suite.
  ADAPTER_DIR = File.expand_path("../adapters", __dir__)

  def self.available_engines
    Dir[File.join(ADAPTER_DIR, "*", "adapter.rb")]
      .map { |f| File.basename(File.dirname(f)) }
      .grep(/\A[a-z][a-z0-9_]*\z/)
      .sort
  end

  # Loads adapters/<engine>/adapter.rb and returns its class,
  # AianBehavior::<CamelCase>Adapter.
  def self.adapter_class(engine)
    unless engine.to_s.match?(/\A[a-z][a-z0-9_]*\z/) && available_engines.include?(engine)
      raise "Unknown AIAN_ENGINE=#{engine.inspect}. Available: #{available_engines.join(", ")}. " \
            "To add one, write adapters/<engine>/adapter.rb defining AianBehavior::<Engine>Adapter."
    end
    require File.join(ADAPTER_DIR, engine, "adapter")
    const_get("#{engine.split("_").map(&:capitalize).join}Adapter")
  end
end
