# 備蓄一覧の品名検索（TICKET-007）。
#
#   search = StockSearch.new(params[:q])
#   search.call(Stock.includes(:item, :location, box: :location).by_expiry)
#
# - 検索語は前後の空白（全角を含む）を除去し、MAX_QUERY_LENGTH 文字までに切り詰める
# - 空・空白のみ・文字列以外（配列 / ハッシュなど）は「検索なし」として relation をそのまま返す
# - Item 名の部分一致。英字の大文字・小文字は区別しない（PostgreSQL の ILIKE）
# - % _ \ は sanitize_sql_like でエスケープし、文字として扱う
# - 渡された relation の並び順・includes を維持する
class StockSearch
  MAX_QUERY_LENGTH = 100

  # @return [String, nil] 正規化した検索語（検索なしなら nil）
  attr_reader :query

  # @param raw_query [Object] 通常は params[:q]
  def initialize(raw_query)
    @query = normalize(raw_query)
  end

  def active?
    !query.nil?
  end

  # @param relation [ActiveRecord::Relation<Stock>]
  # @return [ActiveRecord::Relation<Stock>]
  def call(relation = Stock.all)
    return relation unless active?

    relation.joins(:item).where("items.name ILIKE ?", "%#{Stock.sanitize_sql_like(query)}%")
  end

  private

  def normalize(raw_query)
    return unless raw_query.is_a?(String)

    raw_query.gsub(NormalizesName::SURROUNDING_SPACES, "").first(MAX_QUERY_LENGTH).presence
  end
end
