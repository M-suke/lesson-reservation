class Invitation < ApplicationRecord
  belongs_to :school
  enum :role, User.roles, validate: true
  validates :token_digest, :expires_at, presence: true

  def usable?
    used_at.nil? && expires_at.future?
  end

  def register(user)
    with_lock do
      next :unavailable unless usable?

      user.school = school
      user.role = role
      next :invalid unless user.save

      update!(used_at: Time.current)
      :registered
    end
  end

  def self.issue!(school:, role:)
    token = SecureRandom.urlsafe_base64(32)
    invitation = create!(school: school, role: role, token_digest: Digest::SHA256.hexdigest(token),
                         expires_at: 7.days.from_now)
    [ invitation, token ]
  end
end
