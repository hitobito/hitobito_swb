# frozen_string_literal: true

#  Copyright (c) 2026, Swiss Badminton. This file is part of
#  hitobito_swb and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_swb.

namespace :ts do
  desc "List TS managed records without ts_code and the cause from their last write attempt"
  task sync_errors: :environment do
    sync_errors = Ts::SyncErrors.new
    entries = sync_errors.entries

    entries.group_by(&:cause).each do |cause, list|
      puts "== #{Ts::SyncErrors::CAUSES.fetch(cause)}: #{list.size}"
      list.each { |entry| puts sync_errors.describe(entry) }
    end

    totals = entries.map { |entry| entry.record.class.base_class.name }.tally
    puts "== total: #{entries.size} #{totals}"
  end
end
