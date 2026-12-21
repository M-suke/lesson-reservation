class CreateInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :invitations do |t|
      t.references :school, null: false, foreign_key: true
      t.integer :role, null: false
      t.string :token_digest, null: false, limit: 64
      t.datetime :expires_at, null: false
      t.datetime :used_at
      t.timestamps
    end

    add_index :invitations, :token_digest, unique: true
  end
end
