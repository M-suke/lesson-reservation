class CreateRooms < ActiveRecord::Migration[8.1]
  def change
    create_table :rooms do |t|
      t.references :school, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.timestamps
      t.index [ :school_id, :name ], unique: true
    end
  end
end
