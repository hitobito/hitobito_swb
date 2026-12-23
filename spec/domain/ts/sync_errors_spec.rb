# frozen_string_literal: true

#  Copyright (c) 2026, Swiss Badminton. This file is part of
#  hitobito_swb and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_swb.

require "spec_helper"

describe Ts::SyncErrors do
  subject(:sync_errors) { described_class.new }

  let(:person) { people(:leader) }
  let!(:role) do
    Fabricate(Group::DachverbandGeschaeftsstelle::Interclub.sti_name, person:,
      group: groups(:root_gs))
  end

  def entry_for(record) = sync_errors.entries.find { |entry| entry.record == record }

  def log!(record, level: :error, message: "Create failed", response: nil)
    HitobitoLogEntry.create!(subject: record, category: :ts, level:, message:,
      payload: response && {request: {method: "post"}, response:})
  end

  def ts_error_xml(code, message)
    "<Result><Error><Code>#{code}</Code><Message>#{message}</Message></Error></Result>"
  end

  before { person.update_columns(ts_code: nil) }

  it "lists role and person without ts_code that were never sent" do
    expect(entry_for(role).cause).to eq :never_sent
    expect(entry_for(person).cause).to eq :never_sent
  end

  it "ignores records with ts_code" do
    role.update_columns(ts_code: Faker::Internet.uuid)
    person.update_columns(ts_code: Faker::Internet.uuid)

    expect(entry_for(role)).to be_nil
    expect(entry_for(person)).to be_nil
  end

  it "lists ts managed group without ts_code" do
    group = groups(:brb)
    group.update_columns(ts_code: nil)

    expect(entry_for(group).cause).to eq :never_sent
  end

  it "detects record that already exists in TS" do
    log!(person, response: {code: 200, message: "The Person with MemberID 1 already exists.",
                            xml: ts_error_xml(1003, "already exists")})

    expect(entry_for(person).cause).to eq :exists_in_ts
    expect(sync_errors.describe(entry_for(person))).to include "http=200 | ts_error=1003"
  end

  it "detects failed request without valid response" do
    log!(role, message: "OpenSSL::SSL::SSLError - SSL_read: unexpected eof while reading (x.rb:1)")

    expect(entry_for(role).cause).to eq :no_valid_response
    expect(sync_errors.describe(entry_for(role))).to include "exception=OpenSSL::SSL::SSLError"
  end

  it "detects redirect as missing valid response" do
    log!(role, response: {code: 302, message: "Found"})

    expect(entry_for(role).cause).to eq :no_valid_response
  end

  it "detects rejection by TS" do
    log!(role, response: {code: 200, message: "Invalid data", xml: ts_error_xml(500, "Invalid")})

    expect(entry_for(role).cause).to eq :rejected
  end

  it "detects record whose code could not be stored after writing to TS" do
    log!(role, message: "ActiveRecord::RecordInvalid - Validation failed (x.rb:1)")

    expect(entry_for(role).cause).to eq :code_not_stored
  end

  it "detects record whose code was removed after writing to TS" do
    log!(role, level: :info, response: {code: 200})

    expect(entry_for(role).cause).to eq :code_removed
  end

  it "ignores logs of skipped put" do
    log!(role, message: "Ts::Interface::MissingCode - Need ts_code (x.rb:1)")

    expect(entry_for(role).cause).to eq :never_sent
  end

  it "describes records without personal data" do
    description = sync_errors.describe(entry_for(role))

    expect(description).to eq [
      role.type, role.id, "created=#{role.created_at.to_date}",
      "person=#{person.id}", "person_in_ts=false"
    ].join(" | ")
    expect(description).not_to include person.last_name
  end
end
