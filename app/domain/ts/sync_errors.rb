# frozen_string_literal: true

#  Copyright (c) 2026, Swiss Badminton. This file is part of
#  hitobito_swb and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_swb.

# Finds TS managed records without ts_code and the cause from their last attempt to write to TS.
# Describes them without personal data.
class Ts::SyncErrors
  Entry = Data.define(:record, :cause, :log)

  CAUSES = {
    never_sent: "never sent to TS",
    exists_in_ts: "rejected by TS, already exists there",
    no_valid_response: "no valid response from TS, may exist there",
    rejected: "rejected by TS",
    code_not_stored: "written to TS, storing the code failed",
    code_removed: "written to TS, code removed since"
  }.freeze

  def entries = (roles + people + groups).map { |record| build_entry(record) }

  def describe(entry)
    [entry.record.class.name, entry.record.id,
      "created=#{entry.record.created_at.to_date}", *context(entry.record), *attempt(entry.log)]
      .compact.join(" | ")
  end

  private

  def roles = Role.where(type: Role.ts_managed_types, ts_code: nil).includes(:person, :group).to_a

  def people
    with_ts_roles = Role.where(type: Role.ts_managed_types).select(:person_id)
    Person.where(ts_code: nil, id: with_ts_roles).to_a
  end

  def groups = Group.where(deleted_at: nil, ts_code: nil).select(&:ts_managed?)

  def build_entry(record)
    log = last_attempt(record)
    Entry.new(record:, cause: cause_of(log), log:)
  end

  def last_attempt(record)
    record.ts_logs
      .where.not("message LIKE ?", "#{Ts::Interface::MissingCode.name}%")
      .order(:created_at).last
  end

  def cause_of(log)
    return :never_sent unless log
    return :code_removed if log.level_info?
    return :code_not_stored if exception_class(log).to_s.start_with?("ActiveRecord::")
    return :exists_in_ts if response(log)["message"].to_s.match?(/already exist/i)
    return :no_valid_response if response(log)["code"] != 200

    :rejected
  end

  def context(record)
    case record
    when Role then ["person=#{record.person_id}", "person_in_ts=#{record.person.ts_code.present?}"]
    when Group then ["parent_in_ts=#{record.parent_ts_code.present?}"]
    end
  end

  def attempt(log)
    return unless log

    ["last_attempt=#{log.created_at.to_date}", "http=#{response(log)["code"]}",
      "ts_error=#{ts_error_code(log)}", "exception=#{exception_class(log)}"]
  end

  def exception_class(log) = log.message[/\A([\w:]+) - /, 1]

  def response(log) = log.payload&.dig("response") || {}

  def ts_error_code(log)
    Hash.from_xml(response(log)["xml"].to_s)&.dig("Result", "Error", "Code")
  rescue REXML::ParseException, Nokogiri::XML::SyntaxError
    nil
  end
end
