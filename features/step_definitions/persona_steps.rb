# frozen_string_literal: true
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Engine-neutral steps. They only talk to AIAN_ADAPTER (see adapters/), never to
# an engine directly.

def persona(label)
  @personas ||= {}
  @personas[label] ||= { facts: {}, state_data: {}, handle: nil, result: nil }
end

def handle_for(label)
  p = persona(label)
  p[:handle] ||= AIAN_ADAPTER.applicant(label, facts: p[:facts], state_data: p[:state_data])
end

def result_for(label)
  persona(label)[:result] or raise "No determination has been run for #{label}"
end

def table_to_hash(table)
  table.raw.drop(1).to_h { |k, v| [ k.strip, v.to_s.strip ] }
end

Given("an applicant {string} with these facts:") do |label, table|
  @current = label
  persona(label)[:facts].merge!(table_to_hash(table))
end

Given("the state already holds this data about {string}:") do |label, table|
  persona(label)[:state_data].merge!(table_to_hash(table))
end

Given("the state holds no data bearing on {string}'s exclusion") do |label|
  expect(persona(label)[:state_data]).to be_empty
end

When("the engine determines the community-engagement exclusion for {string}") do |label|
  persona(label)[:result] = AIAN_ADAPTER.determine(handle_for(label))
end

When("the engine runs the next {string} check for {string} with no new information bearing on the exclusion") do |kind, label|
  persona(label)[:result] = AIAN_ADAPTER.next_check(handle_for(label), kind.to_sym, state_data_update: {})
end

When("the engine runs the next {string} check for {string} after the state learns:") do |kind, label, table|
  persona(label)[:result] = AIAN_ADAPTER.next_check(handle_for(label), kind.to_sym, state_data_update: table_to_hash(table))
end

Then("{string} is excluded from the community-engagement requirement") do |label|
  r = result_for(label)
  expect(r.outcome).to eq(:excluded), "expected excluded, engine returned #{r.outcome} (#{r.detail})"
end

Then("{string} is not excluded from the community-engagement requirement") do |label|
  r = result_for(label)
  expect(r.outcome).to eq(:not_excluded), "expected not excluded, engine returned #{r.outcome} (#{r.detail})"
end

Then("{string} is not denied the exclusion for lack of documents") do |label|
  r = result_for(label)
  expect(r.outcome).not_to eq(:not_excluded),
    "engine determined not excluded although the only gap was missing documents (#{r.detail})"
end

Then("{string} was not asked to supply information") do |label|
  r = result_for(label)
  expect(r.member_asked).to be(false), "engine routed the member to a request for information (#{r.detail})"
end

When("the engine runs the next {string} check for {string} and the state re-sends its unchanged data") do |kind, label|
  persona(label)[:result] = AIAN_ADAPTER.next_check(handle_for(label), kind.to_sym, state_data_update: persona(label)[:state_data])
end

# A lead (a provider claim, ANCSA shareholding) is not proof. The engine should
# neither exempt on it alone nor decide the person is subject to the
# requirement; it should hold the case open and ask.
Then("the outcome for {string} is pending") do |label|
  r = result_for(label)
  expect(r.outcome).to eq(:pending), "expected pending, engine returned #{r.outcome} (#{r.detail})"
end

Then("{string} was asked to supply information") do |label|
  r = result_for(label)
  expect(r.member_asked).to be(true), "engine did not ask the member for information (#{r.detail})"
end
