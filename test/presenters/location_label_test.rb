require "test_helper"

class LocationLabelTest < ActiveSupport::TestCase
  test "UNSET is the shared wording for a missing location" do
    assert_equal "場所未設定", LocationLabel::UNSET
    assert_predicate LocationLabel::UNSET, :frozen?
  end

  test "home dashboard and stock card share the same wording" do
    assert_same LocationLabel::UNSET, HomeDashboard::UNSET_LOCATION_LABEL
    assert_same LocationLabel::UNSET, StockCardPresenter::NO_LOCATION_LABEL
  end
end
