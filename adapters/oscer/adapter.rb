# frozen_string_literal: true
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

require "securerandom"

module AianBehavior
  # Adapter for Nava's OSCER (navapbc/oscer, reporting-app).
  #
  # Entry points used (both are OSCER's own intake code, run unmodified):
  #   * channel "api" (default): the same calls Api::CertificationsController#create
  #     makes -- Api::Certifications::CreateRequest.from_request_params(...)
  #     -> #to_certification -> Certifications::CreationService#call. Saving the
  #     Certification publishes "CertificationCreated", which starts
  #     CertificationBusinessProcess, whose first step is
  #     ExclusionDeterminationService.determine (Rules::ExclusionRuleset).
  #   * channel "batch" (OSCER_CHANNEL=batch): UnifiedRecordProcessor#process with a
  #     CSV-shaped record, the path the batch-upload docs describe.
  #
  # The adapter only maps persona facts onto fields OSCER defines. It never
  # decides whether the person meets the 447.51 definition. A fact OSCER has no field for raises NoEngineInput.
  class OscerAdapter < Adapter
    # Boots OSCER's Rails app in the test environment from its own root. This
    # suite's adapter is loaded by path; nothing is copied into OSCER.
    def self.boot!(env)
      app = env.fetch("OSCER_APP") { raise "OSCER_APP must point at oscer/reporting-app" }
      unless env.fetch("RAILS_ENV", "test") == "test"
        raise UnsafeEnvironment, "Refusing to run: RAILS_ENV is #{env['RAILS_ENV'].inspect}; the suite only runs in test."
      end
      unless env["AIAN_RUN_TOKEN"].to_s.match?(/\A\h{32}\z/) && env["AIAN_DB_NAME"].to_s.start_with?(DB_PREFIX)
        raise UnsafeEnvironment, "Refusing to run: start the suite with bin/run, which creates its own throwaway database."
      end

      ENV["RAILS_ENV"] = "test"
      require File.join(app, "config/environment")
      require "factory_bot_rails" # OSCER's own factories, used for neutral defaults only
      # No mail leaves the process, whatever OSCER's configuration says.
      ActionMailer::Base.delivery_method = :test
      ActionMailer::Base.perform_deliveries = false
    end

    DB_PREFIX = "aian_suite_"
    LOOPBACK = [ nil, "", "localhost", "127.0.0.1", "::1" ].freeze

    # Positive proof that this is the database run.sh created moments ago:
    # Rails test environment, a database on this machine, the run's random
    # database name, and the run's random token stored inside it. A
    # production database cannot pass, because it does not hold this run's token.
    def self.assert_safe_environment!
      cfg = ActiveRecord::Base.connection_db_config
      problems = []
      problems << "Rails environment is #{Rails.env}, not test" unless Rails.env.test?
      problems << "database host #{cfg.host.inspect} is not this machine" unless LOOPBACK.include?(cfg.host)
      problems << "database #{cfg.database.inspect} is not this run's (#{ENV['AIAN_DB_NAME']})" unless
        cfg.database == ENV["AIAN_DB_NAME"] && cfg.database.to_s.start_with?(DB_PREFIX)
      problems << "outgoing mail is enabled" if ActionMailer::Base.perform_deliveries
      if problems.empty?
        conn = ActiveRecord::Base.connection
        token = conn.table_exists?("aian_suite_marker") &&
                conn.select_value("SELECT token FROM aian_suite_marker LIMIT 1")
        problems << "the database does not hold this run's token" unless token.present? && token == ENV["AIAN_RUN_TOKEN"]
      end
      return if problems.empty?

      raise UnsafeEnvironment, "Refusing to run: #{problems.join('; ')}."
    end

    AIAN_RACE = "american_indian_or_alaska_native"
    AIAN_EXEMPTION_TYPE = "american_indian_or_alaska_native"

    # Persona facts that are 447.51 / 136.12 bases for the exclusion. OSCER's
    # member data has no field for any of them (see README "What OSCER cannot
    # represent"). A truthy value therefore raises NoEngineInput.
    NO_INPUT_FACTS = %w[
      enrolled_federally_recognized_tribe
      urban_center_resident
      member_state_recognized_tribe
      member_tribe_terminated_since_1940
      descendant_degree_of_tribal_member
      alaska_native
      ancsa_shareholder
      ihs_eligible_136_12
      california_indian_25_usc_1679
    ].freeze

    # Facts that can only push toward "not Indian" or carry no legal effect.
    # Leaving them out of the input is equivalent to sending them.
    DROPPABLE_FACTS = (CONTEXT_FACTS + %w[ihs_determined_not_eligible documents_available]).freeze

    NO_INPUT_STATE_DATA = %w[itu_claim].freeze

    Handle = Struct.new(:label, :facts, :state_data, :member_id, :case_number, :application_date, :certification, keyword_init: true)

    def initialize(channel: ENV.fetch("OSCER_CHANNEL", "api"), state_layer: ENV["OSCER_STATE_LAYER"] == "1")
      @channel = channel
      @state_layer = state_layer
      raise ArgumentError, "OSCER_STATE_LAYER needs the api channel: batch intake has no exemption input" if state_layer && channel != "api"
    end

    def name = "OSCER (#{@channel} intake#{@state_layer ? ', with a state layer' : ''})"

    def reset!
      # Each scenario gets fresh rows. The suite has proved this is the run's
      # own throwaway database; prove it again right before deleting anything.
      self.class.assert_safe_environment!
      [ Determination, Strata::Task, CertificationCase, CertificationOrigin, ExternalActivity, Certification ].each do |model|
        model.delete_all if model.table_exists?
      rescue NameError
        next
      end
    end

    def applicant(label, facts:, state_data:)
      Handle.new(
        label: label,
        facts: facts.dup,
        state_data: state_data.dup,
        member_id: "AIAN-#{SecureRandom.hex(4)}",
        case_number: "C-#{SecureRandom.hex(4)}",
        application_date: Date.current.beginning_of_month + 14
      )
    end

    def determine(handle)
      run(handle, certification_type: "new_application", application_date: handle.application_date,
                  state_data: handle.state_data)
    end

    def next_check(handle, kind, state_data_update: {})
      raise "run the initial determination first" unless handle.certification

      months = { monthly: 1, six_month: 6 }.fetch(kind) { raise ArgumentError, "unknown check #{kind}" }
      # "No new information" means the agency sends the next check without any
      # AI/AN record: re-sending a verification record would itself be a
      # re-verification. Person facts (race box, attestation) are re-sent as-is.
      state = state_data_update
      run(handle, certification_type: "recertification",
                  application_date: handle.application_date >> months,
                  state_data: state, follow_up: true)
    end

    private

    def run(handle, certification_type:, application_date:, state_data:, follow_up: false)
      missing = missing_inputs(handle.facts, state_data)
      certification =
        if @channel == "batch"
          submit_batch(handle, certification_type:, application_date:, state_data:, missing:)
        else
          submit_api(handle, certification_type:, application_date:, state_data:)
        end
      handle.certification = certification unless follow_up
      result = read_result(certification)

      raise NoEngineInput.new(missing.join(", "), observed: result.outcome) if missing.any?

      result
    end

    def missing_inputs(facts, state_data)
      missing = @state_layer ? [] : facts.select { |k, v| NO_INPUT_FACTS.include?(k) && AianBehavior.truthy?(v) }.keys
      unknown = facts.keys - NO_INPUT_FACTS - DROPPABLE_FACTS - %w[race_box_aian self_attests_meets_447_51 documents_requested]
      raise ArgumentError, "fact(s) not in the vocabulary: #{unknown.join(', ')}" if unknown.any?

      return missing if @state_layer

      missing + state_data.select { |k, v| NO_INPUT_STATE_DATA.include?(k) && AianBehavior.truthy?(v) }.keys
    end

    # --- API channel -------------------------------------------------------

    def submit_api(handle, certification_type:, application_date:, state_data:)
      payload = {
        member_id: handle.member_id,
        case_number: handle.case_number,
        application_date: application_date.iso8601,
        certification_requirements: {
          certification_type: certification_type,
          due_date: (application_date + 30).iso8601
        },
        member_data: member_data_json(handle, application_date, state_data)
      }
      # The JSON body as the API controller receives it (parsed, string keys).
      request = Api::Certifications::CreateRequest.from_request_params(JSON.parse(payload.to_json))
      raise "OSCER rejected the request: #{request.errors.full_messages.join('; ')}" if request.invalid?

      Certifications::CreationService.new(request.to_certification).call
    end

    def member_data_json(handle, application_date, state_data)
      facts = handle.facts
      data = {
        name: { first: handle.label.split.first, last: handle.label.split.last },
        account_email: "#{handle.member_id.downcase}@example.test",
        date_of_birth: (application_date << (12 * 35)).iso8601, # 35: outside OSCER's age-based exemptions
        exemptions: []
      }
      data[:race_ethnicity] = AIAN_RACE if AianBehavior.truthy?(facts["race_box_aian"])

      # Self-attestation is the only member-side AI/AN signal OSCER's API can carry:
      # an american_indian_or_alaska_native exemption that is not "verified".
      if AianBehavior.truthy?(facts["self_attests_meets_447_51"])
        status = AianBehavior.truthy?(facts["documents_requested"]) ? "pending" : "unverified"
        data[:exemptions] << { type: AIAN_EXEMPTION_TYPE, value: true, verification_status: status }
      end

      # OSCER_STATE_LAYER=1 only: stand in for the state's own integration layer,
      # which applies the 447.51 definition before calling OSCER and sends the
      # conclusion as a verified exemption. This is the one place the adapter
      # decides, and only in this mode; the default run never does.
      if @state_layer && state_layer_finds_indian?(facts)
        data[:exemptions] << { type: AIAN_EXEMPTION_TYPE, value: true, verification_status: "verified" }
      elsif @state_layer && state_layer_has_lead?(facts, state_data)
        # A lead (a provider claim, ANCSA shareholding) is not proof, so the
        # state layer sends the claim as pending verification.
        data[:exemptions] << { type: AIAN_EXEMPTION_TYPE, value: true, verification_status: "pending" }
      end

      # The agency's existing 447.56 AI/AN cost-sharing determination is carried in
      # OSCER's only AI/AN field: a verified american_indian_or_alaska_native exemption.
      case state_data["aian_cost_sharing_exemption"].to_s.downcase
      when "active"
        data[:exemptions] << { type: AIAN_EXEMPTION_TYPE, value: true, verification_status: "verified" }
      when "ended"
        data[:exemptions] << { type: AIAN_EXEMPTION_TYPE, value: false, verification_status: "verified" }
      end
      data
    end

    # 447.51 routes as the state layer would apply them. A third-degree
    # descendant with no other basis is not Indian on the urban prong.
    def state_layer_finds_indian?(facts)
      t = ->(k) { AianBehavior.truthy?(facts[k]) }
      degree = facts["descendant_degree_of_tribal_member"].to_s
      urban = t["urban_center_resident"] &&
              (t["member_state_recognized_tribe"] || t["member_tribe_terminated_since_1940"] || %w[1 2].include?(degree))
      t["enrolled_federally_recognized_tribe"] || urban ||
        t["alaska_native"] ||
        t["ihs_eligible_136_12"] || t["california_indian_25_usc_1679"]
    end

    def state_layer_has_lead?(facts, state_data)
      AianBehavior.truthy?(facts["ancsa_shareholder"]) || AianBehavior.truthy?(state_data["itu_claim"])
    end

    # --- Batch channel -----------------------------------------------------

    def submit_batch(handle, certification_type:, application_date:, state_data:, missing:)
      if AianBehavior.truthy?(handle.facts["self_attests_meets_447_51"])
        missing << "self_attests_meets_447_51 (batch CSV has no exemption column)"
      end
      if state_data["aian_cost_sharing_exemption"].present?
        missing << "aian_cost_sharing_exemption (batch CSV has no exemption column)"
      end
      record = {
        "member_id" => handle.member_id,
        "case_number" => handle.case_number,
        "member_email" => "#{handle.member_id.downcase}@example.test",
        "application_date" => application_date.iso8601,
        "certification_type" => certification_type,
        "first_name" => handle.label.split.first,
        "last_name" => handle.label.split.last,
        "date_of_birth" => (application_date << (12 * 35)).iso8601
      }
      record["race_ethnicity"] = AIAN_RACE if AianBehavior.truthy?(handle.facts["race_box_aian"])
      UnifiedRecordProcessor.new.process(record)
    end

    # --- Reading OSCER's result ---------------------------------------------

    def read_result(certification)
      kase = CertificationCase.find_by(certification_id: certification.id)
      raise "OSCER did not open a CertificationCase for #{certification.id}" unless kase

      determination = Determination.where(subject: certification).order(created_at: :desc).first
      outcome = determination&.outcome.to_s == "excluded" ? :excluded : :not_excluded
      step = kase.business_process_current_step
      asked = step == CertificationBusinessProcess::REPORT_ACTIVITIES_STEP
      detail = "OSCER step=#{step}, case=#{kase.status}, determination=#{determination&.outcome || 'none'}" \
               "#{determination ? " reasons=#{Array(determination.reasons).join(',')}" : ''}"
      Result.new(outcome: outcome, member_asked: asked, detail: detail)
    end
  end
end
