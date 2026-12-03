class StocksController < ApplicationController
  # GET /stocks
  # @stocks: Enumerable of objects responding to
  #   #name, #location_name, #image_url, #remaining_label, #expiry_label
  # (see app/views/stocks/_stock_card.html.erb). Models arrive in TICKET-021.
  def index
    @stocks = []
  end
end
