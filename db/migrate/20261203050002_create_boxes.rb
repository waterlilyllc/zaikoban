class CreateBoxes < ActiveRecord::Migration[7.1]
  def change
    create_table :boxes do |t|
      t.references :location, null: false, foreign_key: true, index: false
      t.string :name, null: false

      t.timestamps
    end
    # (location_id, name) の複合一意インデックスは location_id 単独の検索も兼ねる
    add_index :boxes, [:location_id, :name], unique: true
  end
end
