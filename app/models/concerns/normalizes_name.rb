# name 属性の前後の空白（全角スペースを含む）を除去する。
# String#strip は全角スペース（U+3000）を除去しないため [[:space:]] で判定する。
module NormalizesName
  extend ActiveSupport::Concern

  SURROUNDING_SPACES = /\A[[:space:]]+|[[:space:]]+\z/

  included do
    normalizes :name, with: ->(name) { name.gsub(SURROUNDING_SPACES, "") }
  end
end
