class CreateSchoolsAndUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :schools do |t|
      t.string :name, null: false
      t.integer :weekly_limit, null: false
      t.integer :reservation_day, null: false
      t.time :reservation_time, null: false
      t.timestamps
    end

    create_table :users do |t|
      t.references :school, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.integer :role, null: false
      t.timestamps
      t.index [ :school_id, :email ], unique: true
    end
  end
end
