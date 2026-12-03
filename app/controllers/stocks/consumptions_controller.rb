module Stocks
  # 在庫を使う（TICKET-010）
  class ConsumptionsController < ApplicationController
    include StockAdjusting

    # POST /stocks/:stock_id/consumption
    # params: amount（任意。省略時 1、残りが少なければ残り全部）
    def create
      adjust_stock(:consume)
    end
  end
end
