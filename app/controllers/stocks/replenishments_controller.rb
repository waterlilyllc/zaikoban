module Stocks
  # 在庫を補充する（TICKET-010）
  class ReplenishmentsController < ApplicationController
    include StockAdjusting

    # POST /stocks/:stock_id/replenishment
    # params: amount（任意。省略時 1）
    def create
      adjust_stock(:replenish)
    end
  end
end
