# frozen_string_literal: true

#  Copyright (c) 2012-2026, Swiss Badminton. This file is part of
#  hitobito_swb and licensed under the Affero General Public License version 3
#  or later. See the COPYING file at the top-level directory or at
#  https://github.com/hitobito/hitobito_swb.

require "spec_helper"

describe Event::ParticipationContactDatasController do
  before { sign_in(admin) }

  let(:admin) { people(:admin) }
  let(:group) { groups(:root) }
  let(:course) { Fabricate(:event, groups: [group]) }
  let(:entry) { assigns(:participation_contact_data) }

  context "PATCH#update" do
    it "creates person" do
      course.update_columns(required_contact_attrs: [])

      category_id = contact_account_categories(:phone_number_person_mobile).id

      patch :update, params: {
        group_id: group.id,
        event_id: course.id,
        event_participation_contact_data: Fabricate.build(:person).attributes.merge(
          phone_numbers_attributes: {"1" => {category_id:, number: "0771234567"}}
        ),
        event_role: {
          type: "Event::Role::Participant"
        }
      }

      expect(entry).to have(0).errors
    end

    it "validates default attrs" do
      admin.phone_numbers.destroy_all
      patch :update, params: {
        group_id: group.id,
        event_id: course.id,
        event_participation_contact_data: {
          birthday: "", country: "", email: "", first_name: "", last_name: "", street: "",
          town: "", zip_code: "", nationality: "", ts_gender: ""
        }
      }
      expect(entry.errors.attribute_names - [:base]).to match_array([:birthday, :country, :email,
        # rubocop:todo Layout/LineLength
        :first_name, :last_name, :phone_numbers, :street, :town, :zip_code, :nationality, :ts_gender])
      # rubocop:enable Layout/LineLength
    end
  end
end
